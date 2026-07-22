import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/pending_approval_model.dart';
import '../services/firestore_paths.dart';

/// Handles `pending_approvals/{uid}` — see PendingApprovalModel for why this
/// collection exists instead of a verification email.
class PendingApprovalRepository {
  final FirestorePaths _paths;
  PendingApprovalRepository({FirebaseFirestore? firestore})
      : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  /// Called right after the requester's Firebase Auth account is created.
  Future<void> submit(PendingApprovalModel request) {
    return _paths.pendingApproval(request.uid).set(request.toCreateMap());
  }

  /// Lets NotProvisionedScreen show the requester their own pending/rejected status.
  Stream<PendingApprovalModel?> watchOwn(String uid) {
    return _paths
        .pendingApproval(uid)
        .snapshots()
        .map((snap) => snap.exists ? PendingApprovalModel.fromSnapshot(snap) : null);
  }

  /// Feeds AdminDashboardScreen's approval queue.
  Stream<List<PendingApprovalModel>> watchPending() {
    return _paths.pendingApprovals
        .where('status', isEqualTo: 'pending')
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map((snap) => snap.docs.map(PendingApprovalModel.fromSnapshot).toList());
  }

  Future<void> approve({required String uid, required String adminUid, String? managerUid}) {
    return _paths.pendingApproval(uid).update({
      'status': 'approved',
      'managerUid': managerUid,
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedBy': adminUid,
    });
  }

  Future<void> reject({required String uid, required String adminUid, String? reason}) {
    return _paths.pendingApproval(uid).update({
      'status': 'rejected',
      'reviewNote': reason,
      'reviewedAt': FieldValue.serverTimestamp(),
      'reviewedBy': adminUid,
    });
  }
}
