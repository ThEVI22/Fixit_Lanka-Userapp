import 'dart:convert';
import 'dart:async'; 
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; 
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart'; 

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const kYellow = Color(0xFFFFD54F);

  // Location Data
  String _locationText = "Locating…";
  bool _locating = true;
  double? _myLat;
  double? _myLng;
  
  // Notification Logic
  bool _hasUnreadNotifications = false;
  StreamSubscription? _notifSubscription;

  @override
  void initState() {
    super.initState();
    _initLocation();
    _setupLiveNotificationListener();
  }

  @override
  void dispose() {
    _notifSubscription?.cancel();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _refreshRedDotManually();
  }

  // ---------------------------------------------------------
  // 🗺️ GET LOCATION
  // ---------------------------------------------------------
  Future<void> _initLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) { _setLocationDefault(); return; }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        _setLocationDefault(); return;
      }

      final pos = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      
      if (mounted) {
        setState(() {
          _myLat = pos.latitude;
          _myLng = pos.longitude;
        });
      }

      final place = await _reverseGeocode(pos.latitude, pos.longitude);

      if (mounted) {
        setState(() {
          _locationText = place;
          _locating = false;
        });
      }

    } catch (e) {
      _setLocationDefault();
    }
  }

  void _setLocationDefault() {
    if (mounted) setState(() { _locationText = "Sri Lanka"; _locating = false; });
  }

  // ---------------------------------------------------------
  // 🔴 LIVE RED DOT LOGIC (Synchronized Fix)
  // ---------------------------------------------------------
  void _setupLiveNotificationListener() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final reportsSnap = await FirebaseFirestore.instance
          .collection('all_reports').where('userId', isEqualTo: user.uid).orderBy('createdAtMs', descending: true).limit(10).get();

      if (reportsSnap.docs.isEmpty) return;
      final reportIds = reportsSnap.docs.map((d) => d.id).toList();

      _notifSubscription = FirebaseFirestore.instance
          .collection('notifications')
          .where('reportId', whereIn: reportIds)
          .orderBy('timestamp', descending: true)
          .limit(100) // Fetch more to skip hidden ones
          .snapshots()
          .listen((snapshot) async {
            
        if (snapshot.docs.isEmpty) return;

        // ✅ REPLICATED LOGIC: SIMPLIFIED & ROBUST
        // Find the newest notification that is RELEVANT to the user.
        QueryDocumentSnapshot? latestValidDoc;
        
        for (final doc in snapshot.docs) {
           final data = doc.data() as Map<String, dynamic>;
           final title = (data['title'] as String? ?? '').toLowerCase();
           final type = data['type'] as String? ?? '';
           final target = data['target'] as String? ?? '';
           final userId = user.uid;

           // 1. Is it CRITICAL? (Always show these)
           bool isCritical = title.contains('approved') || 
                             title.contains('declined') || 
                             title.contains('verified') || 
                             title.contains('assigned') || 
                             title.contains('assignment') || 
                             title.contains('job started') || 
                             title.contains('work started') ||
                             title.contains('completed') ||
                             title.contains('resolved');

           // 2. Is it EXPLICITLY HIDDEN? (Only if NOT critical)
           if (!isCritical) {
              // Hide internal types
              if (['deadline_alert', 'admin_alert', 'internal_issue', 'sick_report', 'site_issue'].contains(type)) continue;

              // Hide based on target (must be user/client/me)
              if (target.isNotEmpty && target != 'user' && target != 'client' && target != userId) continue;

              // Hide based on keywords
              if (title.contains('worker') || title.contains('sick') || title.contains('admin') || title.contains('deadline')) continue;
           }

           // If we got here, it's valid!
           latestValidDoc = doc;
           break; 
        }

        if (latestValidDoc == null) return; // No valid notifications in the top 20

        final latestNotifTime = (latestValidDoc['timestamp'] as Timestamp).toDate();
        
        try {
           final prefs = await SharedPreferences.getInstance();
           
           // ✅ SYNC FIX: Load both Seen and Cleared timestamps
           final lastSeenTs = prefs.getInt('last_seen_notification_ts') ?? 0;
           final lastClearedTs = prefs.getInt('last_cleared_notification_ts') ?? 0;
           
           final lastSeenTime = DateTime.fromMillisecondsSinceEpoch(lastSeenTs);
           final lastClearedTime = DateTime.fromMillisecondsSinceEpoch(lastClearedTs);

           if (mounted) {
             setState(() {
               // ✅ Only show dot if notification is newer than BOTH our seen marker and clear marker
               _hasUnreadNotifications = latestNotifTime.isAfter(lastSeenTime) && 
                                        latestNotifTime.isAfter(lastClearedTime);
             });
           }
        } catch (_) {}
      });
    } catch (_) {}
  }

  Future<void> _refreshRedDotManually() async {
     _notifSubscription?.cancel();
     _setupLiveNotificationListener();
  }

  // ---------------------------------------------------------
  // REVERSE GEOCODE
  // ---------------------------------------------------------
  Future<String> _reverseGeocode(double lat, double lng) async {
    try {
      final url = "https://nominatim.openstreetmap.org/reverse?lat=$lat&lon=$lng&format=json";
      final res = await http.get(Uri.parse(url), headers: {"User-Agent": "FixItLanka-App"});
      if (res.statusCode != 200) return "Sri Lanka";
      final data = json.decode(res.body);
      final addr = data["address"];
      if (addr == null) return "Sri Lanka";
      String city = addr["city"] ?? addr["town"] ?? addr["village"] ?? addr["county"] ?? addr["state"] ?? "Sri Lanka";
      if (city.length > 14) city = "${city.substring(0, 14)}…";
      return city;
    } catch (_) { return "Sri Lanka"; }
  }

  Future<bool> _showLogoutDialog() async {
    return await showDialog<bool>(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => Dialog(
            backgroundColor: Colors.transparent,
            insetPadding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.12), blurRadius: 24, offset: const Offset(0, 14))]),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(height: 56, width: 56, decoration: BoxDecoration(color: Colors.black.withOpacity(0.06), shape: BoxShape.circle), child: const Icon(Icons.logout_rounded, color: Colors.black, size: 28)),
                  const SizedBox(height: 18),
                  Text('Log out from Fixit Lanka?', style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w700), textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Text('You will be taken back to the welcome screen.', style: GoogleFonts.poppins(fontSize: 13, color: Colors.black54), textAlign: TextAlign.center),
                  const SizedBox(height: 22),
                  Row(children: [
                      Expanded(child: OutlinedButton(onPressed: () => Navigator.pop(ctx, false), style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12.5), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), side: BorderSide(color: Colors.black.withOpacity(0.12))), child: Text('Stay', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.black)))),
                      const SizedBox(width: 12),
                      Expanded(child: ElevatedButton(onPressed: () => Navigator.pop(ctx, true), style: ElevatedButton.styleFrom(backgroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), padding: const EdgeInsets.symmetric(vertical: 13)), child: Text('Logout', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white))))
                  ])
                ],
              ),
            ),
          ),
        ) ?? false;
  }

  // ---------------------------------------------------------
  // UI BUILD
  // ---------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () async {
        final shouldLogout = await _showLogoutDialog();
        if (shouldLogout) {
          await FirebaseAuth.instance.signOut();
          if (!mounted) return false;
          Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
        }
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          // ✅ UI FIX: Removes tint and shadow when scrolling to keep it pure white
          surfaceTintColor: Colors.transparent, 
          scrolledUnderElevation: 0,
          
          elevation: 0,
          automaticallyImplyLeading: false,
          toolbarHeight: 72,
          titleSpacing: 16,
          title: Row(
            children: [
              const Icon(Icons.location_on_rounded, size: 20),
              const SizedBox(width: 6),
              Flexible(child: Text(_locating ? "Locating…" : _locationText, overflow: TextOverflow.ellipsis, maxLines: 1, style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w600, color: Colors.black))),
              const SizedBox(width: 4),
              IconButton(splashRadius: 18, onPressed: _initLocation, icon: const Icon(Icons.refresh_rounded, size: 18)),
            ],
          ),
          actions: [
            Stack(alignment: Alignment.center, children: [
                IconButton(icon: const Icon(Icons.notifications_none_rounded, color: Colors.black), onPressed: () async { await Navigator.pushNamed(context, '/user-notifications'); _refreshRedDotManually(); }),
                if (_hasUnreadNotifications) Positioned(top: 12, right: 12, child: Container(width: 10, height: 10, decoration: BoxDecoration(color: Colors.red, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)))),
            ]),
            const SizedBox(width: 8),
          ],
        ),

        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => Navigator.pushNamed(context, '/report/new'),
          backgroundColor: Colors.black,
          label: Row(children: [const Icon(Icons.add_a_photo_rounded, color: Colors.white), const SizedBox(width: 8), Text('Report issue', style: GoogleFonts.poppins(color: Colors.white, fontWeight: FontWeight.w600))]),
        ),

        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---------------- HERO CARD ----------------
                Container(
                  width: double.infinity, padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(color: Colors.black, borderRadius: BorderRadius.circular(22)),
                  child: Stack(
                    children: [
                      Positioned(right: -16, top: -12, child: Container(width: 110, height: 110, decoration: BoxDecoration(color: kYellow.withOpacity(0.25), shape: BoxShape.circle))),
                      Positioned(right: 40, bottom: -18, child: Container(width: 70, height: 70, decoration: BoxDecoration(color: kYellow.withOpacity(0.18), shape: BoxShape.circle))),
                      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('See a road issue?', style: GoogleFonts.poppins(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w600)), const SizedBox(height: 4), Text('Snap it • Tag it • Send it', style: GoogleFonts.poppins(color: Colors.white70, fontSize: 13)), const SizedBox(height: 14), SizedBox(height: 44, child: ElevatedButton.icon(onPressed: () => Navigator.pushNamed(context, '/report/new'), icon: const Icon(Icons.emergency_share_rounded), label: Text('Report now', style: GoogleFonts.poppins(fontWeight: FontWeight.w700)), style: ElevatedButton.styleFrom(backgroundColor: kYellow, foregroundColor: Colors.black, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)))))],),
                    ],
                  ),
                ),

                const SizedBox(height: 18),
                Text('Quick actions', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                GridView(padding: EdgeInsets.zero, shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisExtent: 96, crossAxisSpacing: 12, mainAxisSpacing: 12), children: [
                    _ActionTile(icon: Icons.add_circle_outline_rounded, label: 'Report', onTap: () => Navigator.pushNamed(context, '/report/new')),
                    _ActionTile(icon: Icons.list_alt_rounded, label: 'My reports', onTap: () => Navigator.pushNamed(context, '/user-my-reports')),
                ]),

                const SizedBox(height: 6),
                Text('Categories', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),
                SizedBox(height: 38, child: ListView(scrollDirection: Axis.horizontal, children: const [_Chip('Pothole'), _Chip('Streetlight'), _Chip('Drainage'), _Chip('Signage')])),

                const SizedBox(height: 16),
                Text('Recent nearby reports', style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 10),

                // ----------------------------------------------
                // ✅ LIVE STREAM BUILDER
                // ----------------------------------------------
                if (_myLat == null || _myLng == null)
                   const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: Colors.black)))
                else
                   StreamBuilder<QuerySnapshot>(
                     stream: FirebaseFirestore.instance.collection('all_reports').orderBy('createdAtMs', descending: true).limit(50).snapshots(),
                     builder: (context, snapshot) {
                        if (snapshot.connectionState == ConnectionState.waiting) {
                           return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(color: Colors.black)));
                        }
                        
                        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                           return _buildEmptyState();
                        }

                        // FILTER LOGIC
                        List<Map<String, dynamic>> nearby = [];
                        for (var doc in snapshot.data!.docs) {
                           final data = doc.data() as Map<String, dynamic>;
                           final rLat = data['lat'];
                           final rLng = data['lng'];

                           if (rLat != null && rLng != null) {
                              final double reportLat = (rLat is String) ? double.parse(rLat) : (rLat as num).toDouble();
                              final double reportLng = (rLng is String) ? double.parse(rLng) : (rLng as num).toDouble();

                              final distanceInMeters = Geolocator.distanceBetween(_myLat!, _myLng!, reportLat, reportLng);

                              if (distanceInMeters < 10000) { 
                                 data['distanceKm'] = (distanceInMeters / 1000).toStringAsFixed(1);
                                 nearby.add(data);
                              }
                           }
                        }

                        final displayList = nearby.take(5).toList();

                        if (displayList.isEmpty) {
                           return _buildEmptyState();
                        }

                        return Column(
                           children: displayList.map((report) => _ReportListTile(
                              title: "${report['category'] ?? 'Issue'} reported",
                              subtitle: "${report['locationName'] ?? 'Unknown location'} • ${report['distanceKm']} km away",
                              status: report['status'] ?? 'Pending',
                              color: _getStatusColor(report['status']),
                           )).toList(),
                        );
                     },
                   ),

                const SizedBox(height: 12),
                Center(child: Text('Report • Track • Improve', style: GoogleFonts.poppins(fontSize: 11, letterSpacing: 1.2, color: Colors.black38))),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Container(
       padding: const EdgeInsets.all(24),
       width: double.infinity,
       decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey[200]!)),
       child: Column(children: [
          Icon(Icons.location_off_rounded, color: Colors.grey[400], size: 32),
          const SizedBox(height: 8),
          Text("No reports found nearby", style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 13)),
       ]),
    );
  }

  Color _getStatusColor(String? status) {
    if (status == 'Resolved') return Colors.green;
    if (status == 'In-progress') return Colors.blue;
    if (status == 'Declined') return Colors.red;
    if (status == 'On-Hold') return Colors.orange;
    if (status == 'Pending') return Colors.amber;
    return Colors.grey; 
  }
}

// --------------------------------------------------------------
// SMALL UI WIDGETS
// --------------------------------------------------------------
class _ActionTile extends StatelessWidget {
  final IconData icon; final String label; final VoidCallback onTap;
  const _ActionTile({required this.icon, required this.label, required this.onTap});
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.grey.shade100, borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16), onTap: onTap,
        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [Icon(icon, size: 26, color: Colors.black), const SizedBox(height: 8), Text(label, textAlign: TextAlign.center, maxLines: 2, style: GoogleFonts.poppins(fontSize: 11.5, color: Colors.black87))])),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String text; const _Chip(this.text);
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(right: 10), padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: Colors.grey.shade100, borderRadius: BorderRadius.circular(24), border: Border.all(color: Colors.grey.shade200)),
      child: Text(text, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w500)),
    );
  }
}

class _ReportListTile extends StatelessWidget {
  final String title; final String subtitle; final String status; final Color color;
  const _ReportListTile({required this.title, required this.subtitle, required this.status, required this.color});
  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey.shade200)),
      child: Row(
        children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(color: color.withOpacity(0.12), borderRadius: BorderRadius.circular(12)), child: Icon(Icons.report_gmailerrorred_rounded, color: color)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 14.5, fontWeight: FontWeight.w600)), const SizedBox(height: 2), Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.poppins(fontSize: 12, color: Colors.black54))])),
          const SizedBox(width: 10),
          Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6), decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(24)), child: Text(status, style: GoogleFonts.poppins(fontSize: 11.5, color: color, fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}