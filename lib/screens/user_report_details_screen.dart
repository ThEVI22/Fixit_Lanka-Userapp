import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class UserReportDetailsScreen extends StatelessWidget {
  const UserReportDetailsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final String reportId = ModalRoute.of(context)!.settings.arguments as String;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text('Track Report', style: GoogleFonts.poppins(color: Colors.black, fontSize: 16, fontWeight: FontWeight.w600)),
        centerTitle: true,
        backgroundColor: Colors.grey[50],
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance.collection('all_reports').doc(reportId).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2));
          }
          if (!snapshot.hasData || !snapshot.data!.exists) {
            return const Center(child: Text("Report not found"));
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final status = data['status'] ?? 'Pending';
          final proofPhoto = data['completionPhoto'] ?? data['proofPhoto'];
          final adminReportId = data['adminReportId'] ?? '---';
          final int timestamp = data['createdAtMs'] ?? 0;
          final DateTime dateTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
          final String submittedDate = DateFormat('dd MMM yyyy').format(dateTime);

          // Estimated Date Logic
          String? estDateDisplay;
          if (data['estimatedDate'] != null) {
            try {
              DateTime est;
              if (data['estimatedDate'] is Timestamp) {
                est = (data['estimatedDate'] as Timestamp).toDate();
              } else {
                est = DateTime.fromMillisecondsSinceEpoch(data['estimatedDate']);
              }
              estDateDisplay = DateFormat('dd MMMM yyyy').format(est);
            } catch (_) {}
          }

          return SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. TICKET HEADER
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))]
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text("Report ID", style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey[400], fontWeight: FontWeight.bold, letterSpacing: 1)),
                              const SizedBox(height: 2),
                              Text(adminReportId, style: GoogleFonts.poppins(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black)),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text("Date Submitted", style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey[400], fontWeight: FontWeight.bold, letterSpacing: 1)),
                              const SizedBox(height: 2),
                              Text(submittedDate, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: Colors.black)),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Container(height: 1, color: Colors.grey[100]),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          _buildStatusIcon(status),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(_getStatusTitle(status), style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w700, color: Colors.black)),
                                Text(_getStatusSub(status, data), style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[500], fontWeight: FontWeight.w500)),
                              ],
                            ),
                          )
                        ],
                      ),
                      
                      // ESTIMATED DATE SECTION
                      if (estDateDisplay != null && status != 'Resolved' && status != 'Declined') ...[
                         const SizedBox(height: 20),
                         Container(
                           padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                           decoration: BoxDecoration(
                             color: Colors.blue[50], 
                             borderRadius: BorderRadius.circular(16)
                           ),
                           child: Row(
                             children: [
                               Icon(Icons.calendar_today_rounded, size: 16, color: Colors.blue[700]),
                               const SizedBox(width: 10),
                               Text("Estimated Completion: ", style: GoogleFonts.poppins(fontSize: 12, color: Colors.blue[800])),
                               Text(estDateDisplay, style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.blue[900])),
                             ],
                           ),
                         )
                      ]
                    ],
                  ),
                ),

                const SizedBox(height: 32),

                // 2. PROOF PHOTO (With Preview)
                if (proofPhoto != null) ...[
                  Text("Resolution Evidence", style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14, color: Colors.black)),
                  const SizedBox(height: 12),
                  GestureDetector(
                    onTap: () => _showImagePreview(context, proofPhoto),
                    child: Container(
                      width: double.infinity,
                      height: 200,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        color: Colors.white,
                        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10)],
                        image: DecorationImage(image: NetworkImage(proofPhoto), fit: BoxFit.cover),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            bottom: 12, right: 12,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(color: Colors.black.withOpacity(0.7), borderRadius: BorderRadius.circular(20)),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(Icons.zoom_in, color: Colors.white, size: 14),
                                  const SizedBox(width: 4),
                                  Text("Tap to View", style: GoogleFonts.poppins(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                          )
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                ],

                // 3. TRACKING TIMELINE
                Text("Tracking History", style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 14, color: Colors.black)),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                     boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.03), blurRadius: 15, offset: const Offset(0, 5))]
                  ),
                  child: StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance.collection('notifications')
                        .where('reportId', isEqualTo: reportId)
                        .orderBy('timestamp', descending: true)
                        .snapshots(),
                    builder: (context, notifSnap) {
                      if (notifSnap.connectionState == ConnectionState.waiting) {
                        return const Center(child: Padding(padding: EdgeInsets.all(20), child: CircularProgressIndicator(strokeWidth: 2)));
                      }
                      
                      final docs = notifSnap.data?.docs ?? [];
                      // Filter logic
                      final events = <DocumentSnapshot>[];
                      String? lastTitle;
                      
                      for (var d in docs) {
                         final data = d.data() as Map<String, dynamic>;
                         final type = data['type'];
                         final title = data['title'] ?? "";
                         
                         // 1. Strict Blocklist (Hide Internal/Worker Events)
                         if (title.contains("Attendance")) continue;
                         if (title.contains("Check-In")) continue;
                         if (title.contains("Check-Out")) continue;
                         if (title.contains("Shift Completed")) continue;
                         if (title.contains("You Checked In")) continue;
                         if (title.contains("Removed from Job")) continue;
                         if (title.contains("Replaced")) continue;
                         if (title.contains("Assigned")) continue;
                         if (title.contains("Assignment")) continue;
                         if (title.contains("New Work Order")) continue;
                         
                         // 2. Strict Internal/Worker Event Blocklist (NEW)
                         if (title.contains("Issue Reported")) continue;
                         if (title.contains("Site Issue")) continue;
                         if (title.contains("Sick")) continue; // Covers "Sick Report", "Sick Report Verified/Declined"
                         if (title.contains("Report Sent")) continue;
                         if (title.contains("Worker Report")) continue;

                         // User Requested Filters (Internal Actions)
                         if (title.contains("Report Verified")) continue;
                         if (title.contains("Report Declined")) continue;
                         if (title.contains("Team Update")) continue; 
                         if (title.contains("Job Completed")) continue; // ✅ Hide Internal Completion
                         if (title.contains("Job Resumed")) continue;
                         if (title.contains("Job Paused")) continue;
                         if (title.contains("Deadline")) continue;
                         
                         
                         // Specific internal actions
                         if (title == "Declined") continue; 
                         if (title == "Verified") continue;
                         
                         if (type == 'deadline_alert' || type == 'admin_alert') continue;

                         // 2. Deduplication (Skip if identical to the previous ONE we added)
                         // Since docs are sorted DESC (Newest first), we are iterating backwards in time if we think chronologically,
                         // but for display (Top = Newest), we just want to avoid immediate repetition.
                         if (title == lastTitle) continue;
                         
                         lastTitle = title;
                         events.add(d);
                      }

                      return ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: events.length + 1,
                        itemBuilder: (context, index) {
                          if (index == events.length) {
                             return _buildTrackerItem("Report Submitted", "We received your report.", timestamp, true, isLast: true);
                          }
                          final data = events[index].data() as Map<String, dynamic>;
                          return _buildTrackerItem(
                            data['title'] ?? "Update", 
                            data['message'] ?? data['body'] ?? "", 
                            data['timestamp'], 
                            index == 0 // Latest item is active
                          );
                        }
                      );
                    }
                  ),
                ),
                
                const SizedBox(height: 32),
                
                if (status == 'Declined') 
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(color: Colors.red[50], borderRadius: BorderRadius.circular(16)),
                    child: Text("Reason: ${data['declineReason'] ?? 'None'}", style: GoogleFonts.poppins(color: Colors.red[800], fontSize: 12)),
                  )
              ],
            ),
          );
        },
      ),
    );
  }

  void _showImagePreview(BuildContext context, String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.zero,
        child: Stack(
          alignment: Alignment.center,
          children: [
            GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(color: Colors.black.withOpacity(0.8), width: double.infinity, height: double.infinity),
            ),
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(url, fit: BoxFit.contain),
              ),
            ),
            Positioned(
              top: 40, right: 20,
              child: IconButton(
                icon: const Icon(Icons.close, color: Colors.white, size: 30),
                onPressed: () => Navigator.pop(context),
              ),
            )
          ],
        )
      )
    );
  }

  Widget _buildTrackerItem(String title, String message, dynamic timestamp, bool isLatest, {bool isLast = false}) {
    DateTime? date;
    if (timestamp is Timestamp) date = timestamp.toDate();
    else if (timestamp is int) date = DateTime.fromMillisecondsSinceEpoch(timestamp);
    
    final timeStr = date != null ? DateFormat('hh:mm a').format(date) : "";
    final dateStr = date != null ? DateFormat('MMM dd').format(date) : "";

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Time Column
          SizedBox(
            width: 50,
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(dateStr, style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey[400])),
                  Text(timeStr, style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w600, color: Colors.grey[600])),
                ],
              ),
            ),
          ),
          const SizedBox(width: 14),
          
          // Line & Dot
          Column(
            children: [
              Container(
                width: 14, height: 14,
                decoration: BoxDecoration(
                  color: isLatest ? Colors.black : Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: isLatest ? Colors.black : Colors.grey[300]!, width: isLatest ? 0 : 2)
                ),
                child: isLatest ? const Icon(Icons.check, size: 8, color: Colors.white) : null,
              ),
              if (!isLast)
                Expanded(child: Container(width: 2, color: Colors.grey[200])),
            ],
          ),
          const SizedBox(width: 16),
          
          // Content
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: GoogleFonts.poppins(fontSize: 14, fontWeight: FontWeight.w600, color: isLatest ? Colors.black : Colors.grey[800])),
                  const SizedBox(height: 4),
                  Text(message, style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey[500], height: 1.4)),
                ],
              ),
            ),
          )
        ],
      ),
    );
  }

  Widget _buildStatusIcon(String status) {
    Color color;
    IconData icon;
    switch(status) {
      case 'Resolved': color = Colors.green; icon = Icons.verified; break;
      case 'In-progress': color = Colors.blue; icon = Icons.handyman; break;
      case 'Declined': color = Colors.red; icon = Icons.cancel; break;
      case 'On-Hold': color = Colors.orange; icon = Icons.pause_circle; break;
      default: color = Colors.amber; icon = Icons.pending;
    }
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
      child: Icon(icon, color: color, size: 24),
    );
  }

  String _getStatusTitle(String status) {
    switch(status) {
      case 'Resolved': return "Issue Resolved";
      case 'In-progress': return "Work in Progress";
      case 'Declined': return "Declined";
      case 'On-Hold': return "Suspended";
      case 'Pending': return "Approved";
      default: return "Submitted";
    }
  }

  String _getStatusSub(String status, Map<String, dynamic> data) {
    switch(status) {
      case 'Resolved': return "Verified by Admin";
      case 'In-progress': return "Crew assigned & working";
      case 'Declined': return "Report rejected";
      case 'On-Hold': return data['holdReason'] ?? "On hold";
      case 'Pending': return "Action pending";
      default: return "Pending review";
    }
  }
}