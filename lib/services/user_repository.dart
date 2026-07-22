import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';
import 'firestore_paths.dart';

/// Reads/writes `users/{uid}` profile documents. Role/agency/managerUid are
/// admin-provisioned fields (see docs/FIRESTORE_SCHEMA.md decision #1),
/// EXCEPT a brand-new advisor may self-provision their own doc at signup
/// (see [SessionProvider.register]). [provisionUser] backs both paths —
/// security rules enforce that only an admin may set role 'manager'/'admin',
/// while a signed-in user may create their own doc as an unassigned
/// 'advisor'.
class UserRepository {
  final FirestorePaths _paths;
  UserRepository({FirebaseFirestore? firestore})
      : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  Future<UserModel?> fetchProfile(String uid) async {
    final snap = await _paths.user(uid).get();
    if (!snap.exists) return null;
    return UserModel.fromSnapshot(snap);
  }

  Stream<UserModel?> watchProfile(String uid) {
    return _paths.user(uid).snapshots().map((snap) => snap.exists ? UserModel.fromSnapshot(snap) : null);
  }

  /// A manager's "My Team" list — replaces the hardcoded adv1/adv2 mock dropdown.
  Stream<List<UserModel>> watchTeam(String managerUid) {
    return _paths.users
        .where('managerUid', isEqualTo: managerUid)
        .orderBy('username')
        .snapshots()
        .map((snap) => snap.docs.map(UserModel.fromSnapshot).toList());
  }

  Future<void> updateLastActive(String uid) {
    return _paths.user(uid).update({'updatedAt': FieldValue.serverTimestamp()});
  }

  /// Creates the `users/{uid}` profile that turns an account into a real,
  /// logged-in-capable one — either called by AdminDashboardScreen after
  /// approving a `pending_approvals` request, or by a self-registering
  /// advisor provisioning their own doc directly (rules enforce the
  /// role/managerUid restrictions on the latter).
  Future<void> provisionUser(UserModel profile) {
    return _paths.user(profile.uid).set(profile.toMap());
  }

  /// Feeds the manager picker in AdminDashboardScreen's advisor-approval flow.
  Stream<List<UserModel>> watchManagersForAgency(String agencyId) {
    return _paths.users
        .where('agencyId', isEqualTo: agencyId)
        .where('role', isEqualTo: 'manager')
        .orderBy('username')
        .snapshots()
        .map((snap) => snap.docs.map(UserModel.fromSnapshot).toList());
  }
}
