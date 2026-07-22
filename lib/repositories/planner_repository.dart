import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/planner_model.dart';
import '../services/firestore_paths.dart';

class PlannerRepository {
  final FirestorePaths _paths;
  PlannerRepository({FirebaseFirestore? firestore})
      : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  Stream<PlannerWeekModel> watchWeek(String uid, String weekId) {
    return _paths.plannerWeek(uid, weekId).snapshots().map(PlannerWeekModel.fromSnapshot);
  }

  /// One-shot read (not a live stream) — used by the Month grid view, which
  /// needs several weeks' worth of data at once just to render activity
  /// counts per day, not a live subscription to each of them.
  Future<PlannerWeekModel> fetchWeek(String uid, String weekId) async {
    final snap = await _paths.plannerWeek(uid, weekId).get();
    return PlannerWeekModel.fromSnapshot(snap);
  }

  Future<void> saveWeek(String uid, PlannerWeekModel week) {
    return _paths.plannerWeek(uid, week.weekId).set(week.toMap(), SetOptions(merge: true));
  }
}
