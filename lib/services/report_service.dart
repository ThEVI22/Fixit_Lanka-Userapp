import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

class ReportService {
  final _firestore = FirebaseFirestore.instance;
  final _storage = FirebaseStorage.instance;
  final _auth = FirebaseAuth.instance;

  // ---------------------------------------------------------------------------
  //  UPLOAD MULTIPLE IMAGES
  // ---------------------------------------------------------------------------
  Future<List<String>> uploadImages({
    required String reportId,
    required List<XFile> files,
  }) async {
    final List<String> downloadUrls = [];

    for (final file in files) {
      final ref = _storage
          .ref()
          .child("reports/$reportId/${DateTime.now().millisecondsSinceEpoch}.jpg");

      final uploadTask = await ref.putFile(File(file.path));
      final url = await uploadTask.ref.getDownloadURL();
      downloadUrls.add(url);
    }

    return downloadUrls;
  }

  // ---------------------------------------------------------------------------
  //  SAVE REPORT TO FIRESTORE
  // ---------------------------------------------------------------------------
  Future<void> createReport({
    required String description,
    required String category,
    required double lat,
    required double lng,
    required String address,
    required List<XFile> photos,
  }) async {
    final user = _auth.currentUser;

    if (user == null) {
      throw "User not logged in.";
    }

    // Fetch user profile fields from /users collection
    final userDoc = await _firestore.collection('users').doc(user.uid).get();

    final fullName = userDoc['fullName'] ?? '';
    final nic = userDoc['nic'] ?? '';
    final email = userDoc['email'] ?? user.email ?? '';

    // Create empty report document FIRST (we need the ID for storage paths)
    final docRef = await _firestore.collection('reports').add({
      'uid': user.uid,
      'fullName': fullName,
      'nic': nic,
      'email': email,

      'description': description,
      'category': category,

      'lat': lat,
      'lng': lng,
      'address': address,

      'images': [],                  // will update after upload
      'status': 'pending',           // admin must approve
      'adminFeedback': null,         // Sprint 2 feature

      'createdAt': FieldValue.serverTimestamp(),
    });

    // Upload photos
    final urls = await uploadImages(reportId: docRef.id, files: photos);

    // Update Firestore with image URLs
    await docRef.update({'images': urls});
  }
}
