import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

class UserNotificationsScreen extends StatefulWidget {
  const UserNotificationsScreen({super.key});

  @override
  State<UserNotificationsScreen> createState() => _UserNotificationsScreenState();
}

class _UserNotificationsScreenState extends State<UserNotificationsScreen> {
  DateTime? _lastClearedTime;
  List<QueryDocumentSnapshot> _currentRawDocs = []; // Tracks actual data in list

  @override
  void initState() {
    super.initState();
    _initPreferences();
  }

  Future<void> _initPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    final clearedTs = prefs.getInt('last_cleared_notification_ts');
    if (clearedTs != null) {
      if (mounted) {
        setState(() {
          _lastClearedTime = DateTime.fromMillisecondsSinceEpoch(clearedTs);
        });
      }
    }
  }

  Future<void> _updateLastSeen(List<QueryDocumentSnapshot> docs) async {
    if (docs.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    final latestDoc = docs.first.data() as Map<String, dynamic>;
    final Timestamp? ts = latestDoc['timestamp'];
    if (ts != null) {
      // Sync home screen red dot instantly
      await prefs.setInt('last_seen_notification_ts', ts.millisecondsSinceEpoch + 1000);
    }
  }

  // ✅ SOLUTION: Clear based on the newest notification's actual server time
  Future<void> _handleClearAll() async {
    if (_currentRawDocs.isEmpty) return;
    
    final prefs = await SharedPreferences.getInstance();
    
    // Get the timestamp from the absolute newest notification in the list
    final latestDoc = _currentRawDocs.first.data() as Map<String, dynamic>;
    final Timestamp? serverTs = latestDoc['timestamp'];
    
    // Use the server timestamp if available, otherwise fall back to phone time + buffer
    final DateTime clearTarget = serverTs != null 
        ? serverTs.toDate() 
        : DateTime.now().add(const Duration(seconds: 10));

    await prefs.setInt('last_cleared_notification_ts', clearTarget.millisecondsSinceEpoch);

    if (mounted) {
      setState(() {
        _lastClearedTime = clearTarget;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return const Scaffold(body: Center(child: Text("Please login")));

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Updates', style: GoogleFonts.poppins(color: Colors.black, fontSize: 16, fontWeight: FontWeight.w600)),
        actions: [
          TextButton(
            onPressed: _handleClearAll,
            child: Text("Clear all", style: GoogleFonts.poppins(color: Colors.red, fontWeight: FontWeight.w600, fontSize: 12)),
          )
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('all_reports').where('userId', isEqualTo: userId).orderBy('createdAtMs', descending: true).limit(10).snapshots(),
        builder: (context, reportSnap) {
          if (reportSnap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: Colors.black));
          if (!reportSnap.hasData || reportSnap.data!.docs.isEmpty) return _buildEmptyState();

          final reportIds = reportSnap.data!.docs.map((d) => d.id).toList();

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('notifications').where('reportId', whereIn: reportIds).orderBy('timestamp', descending: true).limit(100).snapshots(),
            builder: (context, notifSnap) {
              if (notifSnap.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: Colors.black));

              final allDocs = notifSnap.data?.docs ?? [];
              _currentRawDocs = allDocs; // Store raw docs for the clear logic

              if (allDocs.isNotEmpty) _updateLastSeen(allDocs);

              // ✅ FILTER: Professional User-Facing Logic
              final visibleDocs = allDocs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final ts = data['timestamp'] as Timestamp?;
                if (ts == null) return false;
                
                final notificationDate = ts.toDate();
                
                // 1. Hide older than 7 days automatically
                final weekAgo = DateTime.now().subtract(const Duration(days: 7));
                if (notificationDate.isBefore(weekAgo)) return false;

                // 2. Hide if at or before the manual "Clear All" marker
                if (_lastClearedTime != null) {
                  if (!notificationDate.isAfter(_lastClearedTime!)) return false;
                }

                // 3. Strict Content Filtering
                final type = data['type'] as String? ?? '';
                final target = data['target'] as String? ?? '';
                final title = (data['title'] as String? ?? '').toLowerCase();
                
                // ✅ RULE 1: STRICT TARGET CHECK
                // If a target is specified, it MUST be either 'user', 'client', or THIS specific user's ID.
                // If it is 'admin', 'worker', or some other UID, we hide it.
                // (We allow empty target as some legacy broadcast notifications might not have it)
                if (target.isNotEmpty && target != 'user' && target != 'client' && target != userId) {
                  return false;
                }

                // ✅ RULE 2: HIDE INTERNAL TYPES
                if (['deadline_alert', 'admin_alert', 'internal_issue', 'sick_report', 'site_issue'].contains(type)) return false;

                // ✅ RULE 3: KEYWORD BLACKLIST (Noise Filtering)
                // Filter out anything related to worker reports, verification, or internal ops
                  const blockedKeywords = [
                  'worker',
                  'sick',
                  // 'verified', // Allow "Approved"
                  // 'declined', // Allow "Declined"
                  'report sent',
                  'issue reported',
                  'site issue',
                  'admin',
                  'shift',
                  'attendance',
                  'check-in',
                  'check-out',
                  'checklist',
                  // 'assigned', // Allow "Assigned"
                  // 'assignment',
                  'deadline' // Hide deadline alerts
                ];

                for (final word in blockedKeywords) {
                  if (title.contains(word)) return false;
                }

                // ✅ RULE 4: EXPLICIT ALLOWLIST (Optional - for safety)
                // We mainly want to show Status Updates (Started, Completed, Paused, Resumed)
                // But the blacklist above should cover most noise.
                
                return true;
              }).toList();

              if (visibleDocs.isEmpty) return _buildEmptyState();

              return ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: visibleDocs.length,
                itemBuilder: (context, index) {
                  final data = visibleDocs[index].data() as Map<String, dynamic>;
                  return _NotificationTile(data: data);
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.notifications_none_rounded, size: 60, color: Colors.grey[200]),
          const SizedBox(height: 16),
          Text("No updates", style: GoogleFonts.poppins(color: Colors.grey[400], fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final Map<String, dynamic> data;
  const _NotificationTile({required this.data});

  @override
  Widget build(BuildContext context) {
    final title = data['title'] ?? 'Update';
    final message = data['message'] ?? '';
    final Timestamp? ts = data['timestamp'];
    final timeStr = ts != null ? DateFormat('MMM dd, hh:mm a').format(ts.toDate()) : 'Just now';

    IconData icon = Icons.info_outline_rounded;
    Color color = Colors.grey;

    if (title.contains("Approved")) { icon = Icons.check_circle_outline_rounded; color = Colors.amber; }
    else if (title.contains("Assigned")) { icon = Icons.engineering_rounded; color = Colors.blue; }
    else if (title.contains("Declined")) { icon = Icons.cancel_outlined; color = Colors.red; }
    else if (title.contains("Started")) { icon = Icons.play_circle_outline_rounded; color = Colors.blue; }
    else if (title.contains("Completed") || title.contains("Resolved")) { icon = Icons.check_circle_rounded; color = Colors.green; }
    else if (title.contains("Hold") || title.contains("Paused")) { icon = Icons.pause_circle_outline_rounded; color = Colors.orange; }
    else if (title.contains("Resumed")) { icon = Icons.play_arrow_rounded; color = Colors.green; }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Colors.grey[50], borderRadius: BorderRadius.circular(16), border: Border.all(color: Colors.grey[200]!)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(padding: const EdgeInsets.all(10), decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: color.withOpacity(0.2))), child: Icon(icon, color: color, size: 20)),
          const SizedBox(width: 14),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text(title, style: GoogleFonts.poppins(fontWeight: FontWeight.w600, fontSize: 14)),
              Text(timeStr, style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey[400])),
            ]),
            const SizedBox(height: 4),
            Text(message, style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[600], height: 1.4)),
          ])),
        ],
      ),
    );
  }
}