// -------------------------------------------------------------
//  REPORT SCREEN — Backend Connected (Firestore + Storage)
//  Saving under: all_reports collection
// -------------------------------------------------------------

import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:geolocator/geolocator.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:http/http.dart' as http;
import 'package:fixit_lanka/services/report_id_service.dart';

import 'status_dialog.dart';
import 'loading_dialog.dart';

class ReportNewScreen extends StatefulWidget {
  const ReportNewScreen({super.key});

  @override
  State<ReportNewScreen> createState() => _ReportNewScreenState();
}

class _ReportNewScreenState extends State<ReportNewScreen> {
  final _descCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  // Media
  final List<XFile> _photos = [];

  // Location
  bool _locating = false;
  bool _resolvingAddress = false;
  String? _nicePlace;
  double? _lat;
  double? _lng;

  // Categories
  final List<String> _categories = ["Pothole", "Streetlight", "Drainage", "Signage"];
  String? _selectedCategory;

  @override
  void dispose() {
    _descCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------
  // PICK IMAGE
  // -------------------------------------------------------------
  Future<void> _pickImage({bool camera = false}) async {
    final picked = await _picker.pickImage(
      source: camera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 85,
    );
    if (picked != null) {
      setState(() => _photos.add(picked));
    }
  }

  // -------------------------------------------------------------
  // LOCATION - CURRENT
  // -------------------------------------------------------------
  Future<void> _useCurrentLocation() async {
    setState(() => _locating = true);

    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) throw "Location services are disabled.";

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        throw "Location permission denied.";
      }

      final pos = await Geolocator.getCurrentPosition();

      _lat = pos.latitude;
      _lng = pos.longitude;

      final url =
          "https://nominatim.openstreetmap.org/reverse?lat=$_lat&lon=$_lng&format=json";

      final res = await http.get(Uri.parse(url), headers: {
        "User-Agent": "FixitLanka-App"
      });

      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        setState(() => _nicePlace = data["display_name"]);
      }
    } catch (e) {
      showStatusDialog(context,
          success: false, title: "Location error", message: e.toString());
    } finally {
      setState(() => _locating = false);
    }
  }

  // -------------------------------------------------------------
  // LOCATION - TYPED ADDRESS
  // -------------------------------------------------------------
  Future<void> _useTypedAddress() async {
    final raw = _addressCtrl.text.trim();
    if (raw.isEmpty) {
      return showStatusDialog(context,
          success: false,
          title: "Missing address",
          message: "Please type a nearby building or street.");
    }

    setState(() => _resolvingAddress = true);

    try {
      final url =
          "https://nominatim.openstreetmap.org/search?q=$raw&format=json&limit=1";

      final res = await http.get(Uri.parse(url), headers: {
        "User-Agent": "FixitLanka-App"
      });

      final results = json.decode(res.body);
      if (results.isEmpty) throw "No matching location found.";

      _lat = double.tryParse(results[0]["lat"]);
      _lng = double.tryParse(results[0]["lon"]);
      _nicePlace = results[0]["display_name"];

      setState(() {});
    } catch (e) {
      showStatusDialog(context,
          success: false,
          title: "Address not found",
          message: e.toString());
    } finally {
      setState(() => _resolvingAddress = false);
    }
  }

  // -------------------------------------------------------------
  // CAN SUBMIT RULES
  // -------------------------------------------------------------
  bool get _canSubmit {
    return _descCtrl.text.trim().length >= 10 &&
        _selectedCategory != null &&
        _lat != null &&
        _lng != null &&
        _photos.isNotEmpty; // MUST HAVE PHOTO
  }

  // -------------------------------------------------------------
  // SUBMIT REPORT
  // -------------------------------------------------------------
  Future<void> _submit() async {
    if (!_canSubmit) {
      return showStatusDialog(
        context,
        success: false,
        title: "Missing fields",
        message: "Please complete all fields before submitting.",
      );
    }

    if (_photos.isEmpty) {
      return showStatusDialog(
        context,
        success: false,
        title: "No photos added",
        message: "Please attach at least one photo.",
      );
    }

    // ⭐ NEW UI LOADING POPUP
    await showLoadingDialog(context, message: "Uploading your report…");

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw "User not logged in.";

      // Fetch user profile
      final userDoc = await FirebaseFirestore.instance
          .collection("users")
          .doc(user.uid)
          .get();

      final fullName = userDoc["fullName"];
      final nic = userDoc["nic"];
      final email = userDoc["email"];

      // Generate a Document ID
      final reportRef = FirebaseFirestore.instance.collection("all_reports").doc();
      final reportId = reportRef.id;

      // Upload photos
      List<String> downloadUrls = [];
      for (var file in _photos) {
        final fileName = file.path.split("/").last;
        final ref = FirebaseStorage.instance
            .ref()
            .child("reports/${user.uid}/$reportId/$fileName");

        await ref.putFile(File(file.path));
        final url = await ref.getDownloadURL();
        downloadUrls.add(url);
      }
      
      final adminReportId = await ReportIdService.generateAdminReportId();
      final nowMs = DateTime.now().millisecondsSinceEpoch;

      // Save report document
      // ✅ FIX: Saving 'userId' ensures "My Reports" screen works
      await reportRef.set({
        "reportId": reportId,
        "adminReportId": adminReportId, 
        "userId": user.uid,
        "fullName": fullName,
        "email": email,
        "nic": nic,
        "description": _descCtrl.text.trim(),
        "category": _selectedCategory,
        "locationName": _nicePlace,
        "lat": _lat,
        "lng": _lng,
        "photos": downloadUrls,
        "status": "Submitted",
        "createdAt": FieldValue.serverTimestamp(),
        "createdAtMs": nowMs,
      });

      // ✅ NOTIFICATION FOR ADMIN
      await FirebaseFirestore.instance.collection("notifications").add({
        "title": "New Report: $_selectedCategory",
        "message": _nicePlace ?? "Location pinned on map",
        "reportId": reportId,
        "target": "admin",
        "type": "admin_alert",
        "timestamp": FieldValue.serverTimestamp(),
        "isRead": false,
      });

      closeLoadingDialog(context); // close popup

      await showStatusDialog(
        context,
        success: true,
        title: "Report submitted 🎉",
        message: "Your report has been successfully uploaded.",
      );

      Navigator.pop(context);

    } catch (e) {
      closeLoadingDialog(context);

      showStatusDialog(
        context,
        success: false,
        title: "Could not submit report",
        message: e.toString(),
      );
    }
  }


  // -------------------------------------------------------------
  // UI BELOW
  // -------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    const black = Colors.black;

    InputDecoration _dec(String hint) => InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.poppins(
              fontSize: 13, color: Colors.black.withOpacity(0.35)),
          filled: true,
          fillColor: Colors.grey.shade100,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.grey.shade300),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: const BorderSide(color: black),
          ),
        );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text("New Report",
            style: GoogleFonts.poppins(
                fontSize: 18, fontWeight: FontWeight.w600, color: black)),
        backgroundColor: Colors.white,
        elevation: 0,
        iconTheme: const IconThemeData(color: black),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // DESCRIPTION
              Text("Description",
                  style: GoogleFonts.poppins(
                      fontSize: 14.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: _descCtrl,
                minLines: 4,
                maxLines: 8,
                decoration: _dec("Describe the issue…"),
                onChanged: (_) => setState(() {}),
              ),

              const SizedBox(height: 20),

              // LOCATION
              Text("Location",
                  style: GoogleFonts.poppins(
                      fontSize: 14.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),

              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.location_on_rounded, color: black),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _nicePlace ?? "Use my current location",
                        style: GoogleFonts.poppins(
                            fontSize: 14, fontWeight: FontWeight.w500),
                        maxLines: 2,
                      ),
                    ),
                    ElevatedButton(
                      onPressed: _locating ? null : _useCurrentLocation,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: black,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      child: _locating
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Text("Use my location"),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              Row(
                children: [
                  Expanded(child: Divider(color: Colors.grey.shade300)),
                  Text("or",
                      style: GoogleFonts.poppins(
                          fontSize: 12,
                          color: Colors.black.withOpacity(0.45))),
                  Expanded(child: Divider(color: Colors.grey.shade300)),
                ],
              ),

              const SizedBox(height: 18),

              Text("Enter a street/building name",
                  style: GoogleFonts.poppins(
                      fontSize: 13.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),

              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _addressCtrl,
                      decoration: _dec("e.g., Galle Road, Colombo 03"),
                      onSubmitted: (_) => _useTypedAddress(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _resolvingAddress ? null : _useTypedAddress,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: black,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: _resolvingAddress
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Text("Find"),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // PHOTOS
              Text("Photos",
                  style: GoogleFonts.poppins(
                      fontSize: 14, fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),

              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _AddTile(
                    label: "Photo",
                    icon: Icons.photo_camera_back_rounded,
                    onTap: () => _showPhotoPicker(),
                  ),
                  ..._photos.map((x) => _Thumb(
                        file: x,
                        onRemove: () =>
                            setState(() => _photos.remove(x)),
                      )),
                ],
              ),

              const SizedBox(height: 20),

              // CATEGORY
              Text("Category",
                  style: GoogleFonts.poppins(
                      fontSize: 14.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 10),

              SizedBox(
                height: 40,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _categories.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 10),
                  itemBuilder: (_, i) {
                    final text = _categories[i];
                    final selected = _selectedCategory == text;

                    return GestureDetector(
                      onTap: () => setState(() => _selectedCategory = text),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24),
                          color: selected
                              ? Colors.orange.withOpacity(0.3)
                              : Colors.grey.shade100,
                          border: Border.all(
                            color:
                                selected ? black : Colors.grey.shade300,
                          ),
                        ),
                        child: Text(
                          text,
                          style: GoogleFonts.poppins(
                              fontSize: 12,
                              fontWeight: selected
                                  ? FontWeight.w700
                                  : FontWeight.w500),
                        ),
                      ),
                    );
                  },
                ),
              ),

              const SizedBox(height: 28),

              // SUBMIT BUTTON
              SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _canSubmit ? _submit : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: black,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: Text("Report",
                      style: GoogleFonts.poppins(
                          fontSize: 15, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------
  // PHOTO PICKER SHEET
  // -------------------------------------------------------------
  void _showPhotoPicker() {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
      builder: (_) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _PickButton(
              label: "Camera",
              icon: Icons.camera_alt_rounded,
              onTap: () {
                Navigator.pop(context);
                _pickImage(camera: true);
              },
            ),
            _PickButton(
              label: "Gallery",
              icon: Icons.photo_library_rounded,
              onTap: () {
                Navigator.pop(context);
                _pickImage(camera: false);
              },
            ),
          ],
        ),
      ),
    );
  }
}



// -------------------------------------------------------------
// SMALL WIDGETS
// -------------------------------------------------------------
class _AddTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _AddTile({required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.grey.shade100,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: 110,
          height: 92,
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.black),
              const SizedBox(height: 8),
              Text(label,
                  style: GoogleFonts.poppins(
                      fontSize: 12, fontWeight: FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  final XFile file;
  final VoidCallback onRemove;

  const _Thumb({required this.file, required this.onRemove});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Container(
          width: 110,
          height: 92,
          decoration: BoxDecoration(
            color: Colors.grey.shade200,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade300),
          ),
          clipBehavior: Clip.hardEdge,
          child: Image.file(File(file.path), fit: BoxFit.cover),
        ),
        Positioned(
          right: 6,
          top: 6,
          child: InkWell(
            onTap: onRemove,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.75),
                shape: BoxShape.circle,
              ),
              child:
                  const Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        )
      ],
    );
  }
}

class _PickButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  const _PickButton(
      {required this.label, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, color: Colors.white),
      label: Text(label,
          style:
              GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w600)),
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.black,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}