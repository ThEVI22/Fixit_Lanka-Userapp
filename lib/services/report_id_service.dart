import 'package:cloud_firestore/cloud_firestore.dart';

class ReportIdService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;

  /// Generates sequential admin-friendly report ID like: R-001, R-002, ...
  static Future<String> generateAdminReportId() async {
    final counterRef = _db.collection("metadata").doc("reportCounter");

    return _db.runTransaction((transaction) async {
      final snap = await transaction.get(counterRef);

      int last = 0;
      if (snap.exists) {
        last = snap.get("lastNumber") ?? 0;
      }

      final newNumber = last + 1;
      transaction.update(counterRef, {"lastNumber": newNumber});

      return "R-${newNumber.toString().padLeft(3, '0')}";
    });
  }
}
