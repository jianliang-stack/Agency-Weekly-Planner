import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

enum ApprovalStatus { pending, approved, rejected }

extension ApprovalStatusX on ApprovalStatus {
  static ApprovalStatus fromString(String value) {
    switch (value) {
      case 'approved':
        return ApprovalStatus.approved;
      case 'rejected':
        return ApprovalStatus.rejected;
      default:
        return ApprovalStatus.pending;
    }
  }

  String get value {
    switch (this) {
      case ApprovalStatus.pending:
        return 'pending';
      case ApprovalStatus.approved:
        return 'approved';
      case ApprovalStatus.rejected:
        return 'rejected';
    }
  }
}

/// Maps to `pending_approvals/{uid}` — doc ID matches the requester's Firebase
/// Auth uid. Spark-plan stand-in for an email-verification flow: self-service
/// registration writes one of these instead of triggering an email, and an
/// admin approves/rejects it from AdminDashboardScreen (see
/// docs/FIRESTORE_SCHEMA.md).
class PendingApprovalModel extends Equatable {
  final String uid;
  final String email;
  final String username;
  final String requestedRole; // 'manager' | 'advisor'
  final String agencyId;
  final String? managerUid;
  final ApprovalStatus status;
  final String? reviewNote;
  final DateTime? createdAt;
  final DateTime? reviewedAt;
  final String? reviewedBy;

  const PendingApprovalModel({
    required this.uid,
    required this.email,
    required this.username,
    required this.requestedRole,
    required this.agencyId,
    this.managerUid,
    this.status = ApprovalStatus.pending,
    this.reviewNote,
    this.createdAt,
    this.reviewedAt,
    this.reviewedBy,
  });

  factory PendingApprovalModel.fromMap(String uid, Map<String, dynamic> map) {
    return PendingApprovalModel(
      uid: uid,
      email: map['email'] as String? ?? '',
      username: map['username'] as String? ?? '',
      requestedRole: map['requestedRole'] as String? ?? 'advisor',
      agencyId: map['agencyId'] as String? ?? '',
      managerUid: map['managerUid'] as String?,
      status: ApprovalStatusX.fromString(map['status'] as String? ?? 'pending'),
      reviewNote: map['reviewNote'] as String?,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      reviewedAt: (map['reviewedAt'] as Timestamp?)?.toDate(),
      reviewedBy: map['reviewedBy'] as String?,
    );
  }

  factory PendingApprovalModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    return PendingApprovalModel.fromMap(snap.id, snap.data() ?? const {});
  }

  /// Used only for the initial `create` — status always starts 'pending' and
  /// the review fields are absent until an admin acts on the request.
  Map<String, dynamic> toCreateMap() {
    return {
      'uid': uid,
      'email': email,
      'username': username,
      'requestedRole': requestedRole,
      'agencyId': agencyId,
      'managerUid': managerUid,
      'status': 'pending',
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  @override
  List<Object?> get props =>
      [uid, email, username, requestedRole, agencyId, managerUid, status, reviewNote, reviewedBy];
}
