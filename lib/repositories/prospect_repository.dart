import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/prospect_model.dart';
import '../services/firestore_paths.dart';

class ProspectRepository {
  final FirestorePaths _paths;
  ProspectRepository({FirebaseFirestore? firestore})
      : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  Stream<List<ProspectModel>> watchAll(String uid) {
    return _paths
        .prospects(uid)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map(ProspectModel.fromSnapshot).toList());
  }

  Future<void> add(String uid, ProspectModel prospect) {
    return _paths.prospects(uid).add(prospect.toMap());
  }

  Future<void> delete(String uid, String prospectId) {
    return _paths.prospects(uid).doc(prospectId).delete();
  }

  Future<void> setStage(String uid, String prospectId, String stage) {
    return _paths.prospects(uid).doc(prospectId).update({
      'stage': stage,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> setFavorite(String uid, String prospectId, bool favorite) {
    return _paths.prospects(uid).doc(prospectId).update({
      'favorite': favorite,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}
