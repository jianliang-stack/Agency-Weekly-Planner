import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

import '../constants/app_constants.dart';

/// Maps to `users/{uid}/matrixWeeks/{weekId}`. Doc ID = ISO week string, e.g. "2026-W28".
class MatrixWeekModel extends Equatable {
  final String weekId;
  final Map<String, Map<String, int>> entries; // entries[activityId][day] = count
  final String leaderNotes;
  final DateTime? updatedAt;

  const MatrixWeekModel({
    required this.weekId,
    required this.entries,
    this.leaderNotes = '',
    this.updatedAt,
  });

  factory MatrixWeekModel.empty(String weekId) {
    return MatrixWeekModel(
      weekId: weekId,
      entries: {
        for (final act in kActivitiesList) act.id: {for (final day in kMatrixDays) day: 0},
      },
    );
  }

  factory MatrixWeekModel.fromMap(String weekId, Map<String, dynamic> map) {
    final rawEntries = (map['entries'] as Map<String, dynamic>?) ?? const {};
    final entries = <String, Map<String, int>>{};
    for (final act in kActivitiesList) {
      final rawDayCounts = (rawEntries[act.id] as Map<String, dynamic>?) ?? const {};
      entries[act.id] = {for (final day in kMatrixDays) day: (rawDayCounts[day] as num?)?.toInt() ?? 0};
    }
    return MatrixWeekModel(
      weekId: weekId,
      entries: entries,
      leaderNotes: map['leaderNotes'] as String? ?? '',
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  factory MatrixWeekModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    if (!snap.exists) return MatrixWeekModel.empty(snap.id);
    return MatrixWeekModel.fromMap(snap.id, snap.data() ?? const {});
  }

  Map<String, dynamic> toMap() {
    return {
      'weekId': weekId,
      'entries': entries,
      'leaderNotes': leaderNotes,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  int countFor(String activityId, String day) => entries[activityId]?[day] ?? 0;

  /// Mirrors calculateMatrix()'s row_total_ calculation: sum of counts across all days * pts.
  int activityTotalPoints(String activityId) {
    final act = kActivitiesList.firstWhere((a) => a.id == activityId);
    final totalCount = (entries[activityId] ?? const {}).values.fold(0, (a, b) => a + b);
    return totalCount * act.pts;
  }

  /// Mirrors calculateMatrix()'s dailyTotals accumulation.
  int dailyTotalPoints(String day) {
    var total = 0;
    for (final act in kActivitiesList) {
      total += countFor(act.id, day) * act.pts;
    }
    return total;
  }

  int get weeklyTotalPoints => kMatrixDays.fold(0, (sum, day) => sum + dailyTotalPoints(day));

  int get totalApproaches => kMatrixDays.fold(0, (sum, day) => sum + countFor('approach', day));
  int get totalPresentations => kMatrixDays.fold(0, (sum, day) => sum + countFor('pres', day));
  int get totalCasesClosed => kMatrixDays.fold(0, (sum, day) => sum + countFor('close', day));

  double get closingRatioPercent =>
      totalPresentations > 0 ? (totalCasesClosed / totalPresentations) * 100 : 0;

  MatrixWeekModel copyWithCount(String activityId, String day, int count) {
    final updatedActivity = Map<String, int>.from(entries[activityId] ?? const {});
    updatedActivity[day] = count;
    return MatrixWeekModel(
      weekId: weekId,
      entries: {...entries, activityId: updatedActivity},
      leaderNotes: leaderNotes,
      updatedAt: updatedAt,
    );
  }

  MatrixWeekModel copyWithLeaderNotes(String notes) {
    return MatrixWeekModel(weekId: weekId, entries: entries, leaderNotes: notes, updatedAt: updatedAt);
  }

  @override
  List<Object?> get props => [weekId, entries, leaderNotes];
}
