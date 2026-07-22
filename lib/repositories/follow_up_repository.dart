import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/follow_up_model.dart';
import '../services/firestore_paths.dart';

class FollowUpRepository {
  final FirestorePaths _paths;
  FollowUpRepository({FirebaseFirestore? firestore})
      : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  Stream<List<FollowUpModel>> watchAll(String uid) {
    return _paths
        .followUps(uid)
        .orderBy('date', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map(FollowUpModel.fromSnapshot).toList());
  }

  Future<void> add(String uid, FollowUpModel followUp) {
    return _paths.followUps(uid).add(followUp.toMap());
  }

  Future<void> setResolved(String uid, String followUpId, bool resolved) {
    return _paths.followUps(uid).doc(followUpId).update({'resolved': resolved});
  }

  Future<void> delete(String uid, String followUpId) {
    return _paths.followUps(uid).doc(followUpId).delete();
  }
}
