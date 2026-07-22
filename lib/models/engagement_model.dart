import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Maps to the singleton doc `users/{uid}/settings/engagement`.
/// Backs AdvisorDashboardScreen's daily check-in streak and the MDRT tier the
/// advisor is currently chasing — separate from `settings/dashboard`
/// (DashboardSettingsModel) so the two concerns (financial targets vs. daily
/// engagement/gamification state) don't collide in one document's writes.
class EngagementModel extends Equatable {
  final int currentStreak;
  final int longestStreak;
  final DateTime? lastCheckInDate; // date-only granularity (time component ignored)
  final String targetTierId; // 'member' | 'cot' | 'tot' — see kMdrtTiers

  const EngagementModel({
    this.currentStreak = 0,
    this.longestStreak = 0,
    this.lastCheckInDate,
    this.targetTierId = 'member',
  });

  factory EngagementModel.fromMap(Map<String, dynamic> map) {
    return EngagementModel(
      currentStreak: (map['currentStreak'] as num?)?.toInt() ?? 0,
      longestStreak: (map['longestStreak'] as num?)?.toInt() ?? 0,
      lastCheckInDate: (map['lastCheckInDate'] as Timestamp?)?.toDate(),
      targetTierId: map['targetTierId'] as String? ?? 'member',
    );
  }

  factory EngagementModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    if (!snap.exists) return const EngagementModel();
    return EngagementModel.fromMap(snap.data() ?? const {});
  }

  Map<String, dynamic> toMap() {
    return {
      'currentStreak': currentStreak,
      'longestStreak': longestStreak,
      'lastCheckInDate': lastCheckInDate != null ? Timestamp.fromDate(lastCheckInDate!) : null,
      'targetTierId': targetTierId,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  EngagementModel copyWith({
    int? currentStreak,
    int? longestStreak,
    DateTime? lastCheckInDate,
    String? targetTierId,
  }) {
    return EngagementModel(
      currentStreak: currentStreak ?? this.currentStreak,
      longestStreak: longestStreak ?? this.longestStreak,
      lastCheckInDate: lastCheckInDate ?? this.lastCheckInDate,
      targetTierId: targetTierId ?? this.targetTierId,
    );
  }

  @override
  List<Object?> get props => [currentStreak, longestStreak, lastCheckInDate, targetTierId];
}
