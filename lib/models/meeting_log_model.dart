import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Meeting lifecycle stages surfaced in AdvisorDashboardScreen's check-in card.
enum MeetingStage { presentation, followUp, closing }

extension MeetingStageX on MeetingStage {
  static MeetingStage fromString(String value) {
    switch (value) {
      case 'followUp':
        return MeetingStage.followUp;
      case 'closing':
        return MeetingStage.closing;
      default:
        return MeetingStage.presentation;
    }
  }

  String get value => switch (this) {
        MeetingStage.presentation => 'presentation',
        MeetingStage.followUp => 'followUp',
        MeetingStage.closing => 'closing',
      };

  String get label => switch (this) {
        MeetingStage.presentation => 'Presentation',
        MeetingStage.followUp => 'Follow-up',
        MeetingStage.closing => 'Closing',
      };
}

/// Maps to `users/{uid}/meetingLogs/{logId}`.
/// `photoAttachmentCount` tracks how many reference photos the advisor
/// attached at log time. Actual photo bytes are NOT uploaded to Firestore —
/// AdvisorDashboardScreen's attachment slots are wired to image_picker for
/// local preview only; hooking them up to real storage needs Firebase
/// Storage enabled (Blaze plan) plus a `photoUrls` upload step, intentionally
/// left as a follow-up (see AdvisorDashboardScreen's _MeetingCheckInCard doc
/// comment).
class MeetingLogModel extends Equatable {
  final String id;
  final String clientName;
  final MeetingStage stage;
  final String notes;
  final int photoAttachmentCount;
  final DateTime? createdAt;

  const MeetingLogModel({
    this.id = '',
    required this.clientName,
    required this.stage,
    this.notes = '',
    this.photoAttachmentCount = 0,
    this.createdAt,
  });

  factory MeetingLogModel.fromMap(String id, Map<String, dynamic> map) {
    return MeetingLogModel(
      id: id,
      clientName: map['clientName'] as String? ?? '',
      stage: MeetingStageX.fromString(map['stage'] as String? ?? 'presentation'),
      notes: map['notes'] as String? ?? '',
      photoAttachmentCount: (map['photoAttachmentCount'] as num?)?.toInt() ?? 0,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
    );
  }

  factory MeetingLogModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    return MeetingLogModel.fromMap(snap.id, snap.data() ?? const {});
  }

  Map<String, dynamic> toMap() {
    return {
      'clientName': clientName,
      'stage': stage.value,
      'notes': notes,
      'photoAttachmentCount': photoAttachmentCount,
      'createdAt': FieldValue.serverTimestamp(),
    };
  }

  @override
  List<Object?> get props => [id, clientName, stage, notes, photoAttachmentCount];
}
