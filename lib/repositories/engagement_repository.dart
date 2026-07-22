import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/engagement_model.dart';
import '../services/firestore_paths.dart';

class EngagementRepository {
  final FirestorePaths _paths;
  EngagementRepository({FirebaseFirestore? firestore})
      : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  Stream<EngagementModel> watch(String uid) {
    return _paths.engagement(uid).snapshots().map(EngagementModel.fromSnapshot);
  }

  Future<void> save(String uid, EngagementModel engagement) {
    return _paths.engagement(uid).set(engagement.toMap(), SetOptions(merge: true));
  }
}
