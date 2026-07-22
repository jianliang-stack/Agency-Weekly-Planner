import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/matrix_model.dart';
import '../services/firestore_paths.dart';

class MatrixRepository {
  final FirestorePaths _paths;
  MatrixRepository({FirebaseFirestore? firestore})
      : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  Stream<MatrixWeekModel> watchWeek(String uid, String weekId) {
    return _paths.matrixWeek(uid, weekId).snapshots().map(MatrixWeekModel.fromSnapshot);
  }

  /// One-shot read (not a live stream) — used by the Monthly Dashboard's
  /// activity heatmap, which needs several past weeks' totals at once rather
  /// than a live subscription to each of them.
  Future<MatrixWeekModel> fetchWeek(String uid, String weekId) async {
    final snap = await _paths.matrixWeek(uid, weekId).get();
    return MatrixWeekModel.fromSnapshot(snap);
  }

  Future<void> saveWeek(String uid, MatrixWeekModel week) {
    return _paths.matrixWeek(uid, week.weekId).set(week.toMap(), SetOptions(merge: true));
  }
}
