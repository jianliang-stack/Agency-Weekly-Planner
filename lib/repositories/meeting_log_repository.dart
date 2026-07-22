import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/meeting_log_model.dart';
import '../services/firestore_paths.dart';

class MeetingLogRepository {
  final FirestorePaths _paths;
  MeetingLogRepository({FirebaseFirestore? firestore})
      : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  Stream<List<MeetingLogModel>> watchRecent(String uid, {int limit = 20}) {
    return _paths
        .meetingLogs(uid)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(MeetingLogModel.fromSnapshot).toList());
  }

  Future<void> add(String uid, MeetingLogModel log) {
    return _paths.meetingLogs(uid).add(log.toMap());
  }

  Future<void> delete(String uid, String logId) {
    return _paths.meetingLogs(uid).doc(logId).delete();
  }
}
