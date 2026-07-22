import 'package:cloud_firestore/cloud_firestore.dart';

/// Centralized Firestore collection/document references matching docs/FIRESTORE_SCHEMA.md.
/// Keeping path construction in one place avoids typo drift between services and screens.
class FirestorePaths {
  final FirebaseFirestore _db;
  FirestorePaths(this._db);

  CollectionReference<Map<String, dynamic>> get users => _db.collection('users');

  DocumentReference<Map<String, dynamic>> user(String uid) => users.doc(uid);

  CollectionReference<Map<String, dynamic>> prospects(String uid) =>
      user(uid).collection('prospects');

  CollectionReference<Map<String, dynamic>> policies(String uid) =>
      user(uid).collection('policies');

  CollectionReference<Map<String, dynamic>> followUps(String uid) =>
      user(uid).collection('followUps');

  CollectionReference<Map<String, dynamic>> plannerWeeks(String uid) =>
      user(uid).collection('plannerWeeks');

  DocumentReference<Map<String, dynamic>> plannerWeek(String uid, String weekId) =>
      plannerWeeks(uid).doc(weekId);

  CollectionReference<Map<String, dynamic>> matrixWeeks(String uid) =>
      user(uid).collection('matrixWeeks');

  DocumentReference<Map<String, dynamic>> matrixWeek(String uid, String weekId) =>
      matrixWeeks(uid).doc(weekId);

  DocumentReference<Map<String, dynamic>> dashboardSettings(String uid) =>
      user(uid).collection('settings').doc('dashboard');

  /// Streak/gamification state — separate doc, same `settings` collection
  /// (and same security rule) as dashboardSettings, so no new rules needed.
  DocumentReference<Map<String, dynamic>> engagement(String uid) =>
      user(uid).collection('settings').doc('engagement');

  CollectionReference<Map<String, dynamic>> meetingLogs(String uid) =>
      user(uid).collection('meetingLogs');

  /// Top-level (not per-user) — doc ID is the requester's Firebase Auth uid.
  CollectionReference<Map<String, dynamic>> get pendingApprovals => _db.collection('pending_approvals');

  DocumentReference<Map<String, dynamic>> pendingApproval(String uid) => pendingApprovals.doc(uid);
}
