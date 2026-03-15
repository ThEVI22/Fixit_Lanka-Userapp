import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

class UserMyReportsScreen extends StatelessWidget {
  const UserMyReportsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final String? userId = FirebaseAuth.instance.currentUser?.uid;

    if (userId == null) {
      return const Scaffold(body: Center(child: Text("Please login to view reports")));
    }

    return Scaffold(
      backgroundColor: Colors.grey[50], // ✅ Preserved Background
      appBar: AppBar(
        backgroundColor: Colors.grey[50], // Blends with background
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.black, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'My Reports',
          style: GoogleFonts.poppins(color: Colors.black, fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('all_reports')
            .where('userId', isEqualTo: userId)
            .orderBy('createdAtMs', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator(color: Colors.black, strokeWidth: 2));
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return _buildEmptyState();
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            itemCount: snapshot.data!.docs.length,
            itemBuilder: (context, index) {
              final doc = snapshot.data!.docs[index];
              final data = doc.data() as Map<String, dynamic>;
              
              return _ReportCard(
                data: data,
                onTap: () {
                  Navigator.pushNamed(context, '/user-report-details', arguments: doc.id);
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
          Container(
            padding: const EdgeInsets.all(30),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, 10))]
            ),
            child: Icon(Icons.folder_open_rounded, size: 60, color: Colors.grey[300]),
          ),
          const SizedBox(height: 24),
          Text("No reports found", style: GoogleFonts.poppins(color: Colors.black, fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          Text("Your submission history will appear here.", style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 13)),
        ],
      ),
    );
  }
}

class _ReportCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final VoidCallback onTap;

  const _ReportCard({required this.data, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final status = data['status'] ?? 'Pending';
    final category = data['category'] ?? 'Issue';
    final location = data['locationName'] ?? 'Unknown Location';
    final adminReportId = data['adminReportId'] ?? '---';
    
    final int timestamp = data['createdAtMs'] ?? 0;
    final DateTime dateTime = DateTime.fromMillisecondsSinceEpoch(timestamp);
    final String formattedDate = DateFormat('dd MMM yyyy').format(dateTime);

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04), 
            blurRadius: 20, 
            offset: const Offset(0, 8)
          )
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Row: ID and Status Pill
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(12)),
                      child: Text(adminReportId, style: GoogleFonts.poppins(fontSize: 10, fontWeight: FontWeight.w700, color: Colors.grey[600])),
                    ),
                    _buildStatusPill(status),
                  ],
                ),
                const SizedBox(height: 16),
                
                // Content Row
                Row(
                  children: [
                    Container(
                      width: 50, height: 50,
                      decoration: BoxDecoration(
                        color: _getCategoryColor(category).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(_getCategoryIcon(category), color: _getCategoryColor(category), size: 24),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            category,
                            style: GoogleFonts.poppins(fontWeight: FontWeight.w700, fontSize: 15, color: Colors.black),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            location,
                            maxLines: 1, 
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(color: Colors.grey[500], fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                
                // Date Footer
                Container(height: 1, color: Colors.grey[50]),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.calendar_month_rounded, size: 14, color: Colors.grey[400]),
                    const SizedBox(width: 6),
                    Text(
                      "Submitted on $formattedDate",
                      style: GoogleFonts.poppins(color: Colors.grey[400], fontSize: 11, fontWeight: FontWeight.w500),
                    ),
                    const Spacer(),
                    Icon(Icons.arrow_forward_ios_rounded, size: 12, color: Colors.grey[300])
                  ],
                )
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPill(String status) {
    Color color;
    String text;
    switch (status) {
      case 'Resolved': color = Colors.green; text = "Fixed"; break;
      case 'In-progress': color = Colors.blue; text = "Active"; break;
      case 'Declined': color = Colors.red; text = "Declined"; break;
      case 'On-Hold': color = Colors.orange; text = "Paused"; break;
      case 'Pending': color = Colors.amber; text = "Approved"; break;
      default: color = Colors.grey; text = "Submitted";
    }

    return Row(
      children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(text, style: GoogleFonts.poppins(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
      ],
    );
  }

  Color _getCategoryColor(String? category) {
    switch (category) {
      case 'Streetlight': return Colors.amber;
      case 'Pothole': return Colors.grey.shade700;
      case 'Drainage': return Colors.blue;
      case 'Signage': return Colors.red;
      default: return Colors.indigo;
    }
  }

  IconData _getCategoryIcon(String? category) {
    switch (category) {
      case 'Streetlight': return Icons.lightbulb_rounded;
      case 'Pothole': return Icons.edit_road_rounded;
      case 'Drainage': return Icons.water_drop_rounded;
      case 'Signage': return Icons.traffic_rounded;
      default: return Icons.report_problem_rounded;
    }
  }
}