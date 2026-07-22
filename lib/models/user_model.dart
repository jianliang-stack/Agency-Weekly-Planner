import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import 'user_role.dart';

/// Maps to `users/{uid}`.
class UserModel extends Equatable {
  final String uid;
  final String email;
  final String username;
  final String agencyId;
  final UserRole role;
  final String? managerUid;
  final bool active;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const UserModel({
    required this.uid,
    required this.email,
    required this.username,
    required this.agencyId,
    required this.role,
    this.managerUid,
    this.active = true,
    this.createdAt,
    this.updatedAt,
  });

  factory UserModel.fromMap(String uid, Map<String, dynamic> map) {
    return UserModel(
      uid: uid,
      email: map['email'] as String? ?? '',
      username: map['username'] as String? ?? '',
      agencyId: map['agencyId'] as String? ?? '',
      role: UserRoleX.fromString(map['role'] as String? ?? 'advisor'),
      managerUid: map['managerUid'] as String?,
      active: map['active'] as bool? ?? true,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  factory UserModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    return UserModel.fromMap(snap.id, snap.data() ?? const {});
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'email': email,
      'username': username,
      'agencyId': agencyId,
      'role': role.value,
      'managerUid': managerUid,
      'active': active,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  UserModel copyWith({
    String? username,
    String? agencyId,
    UserRole? role,
    String? managerUid,
    bool? active,
  }) {
    return UserModel(
      uid: uid,
      email: email,
      username: username ?? this.username,
      agencyId: agencyId ?? this.agencyId,
      role: role ?? this.role,
      managerUid: managerUid ?? this.managerUid,
      active: active ?? this.active,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  @override
  List<Object?> get props => [uid, email, username, agencyId, role, managerUid, active];
}
