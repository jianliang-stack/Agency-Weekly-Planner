import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/policy_model.dart';
import '../services/firestore_paths.dart';

class PolicyRepository {
  final FirestorePaths _paths;
  PolicyRepository({FirebaseFirestore? firestore})
      : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  Stream<List<PolicyModel>> watchAll(String uid) {
    return _paths
        .policies(uid)
        .orderBy('date', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map(PolicyModel.fromSnapshot).toList());
  }

  Future<void> add(String uid, PolicyModel policy) {
    return _paths.policies(uid).add(policy.toMap());
  }

  Future<void> delete(String uid, String policyId) {
    return _paths.policies(uid).doc(policyId).delete();
  }
}
