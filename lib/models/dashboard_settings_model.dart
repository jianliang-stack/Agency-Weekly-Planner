import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Maps to the singleton doc `users/{uid}/settings/dashboard`.
/// Holds Module 2 recruiting inputs and Module 4 target inputs, which in the
/// original index.html were plain <input> values with no persistence at all.
class DashboardSettingsModel extends Equatable {
  final double targetFyc;
  final double? actualFycOverride; // null => derive from summing PolicyModel.fyc, matches renderPolicies()
  final int recBYB;
  final int recTraining;
  final DateTime? updatedAt;

  const DashboardSettingsModel({
    this.targetFyc = 10000,
    this.actualFycOverride,
    this.recBYB = 0,
    this.recTraining = 0,
    this.updatedAt,
  });

  factory DashboardSettingsModel.fromMap(Map<String, dynamic> map) {
    return DashboardSettingsModel(
      targetFyc: (map['targetFyc'] as num?)?.toDouble() ?? 10000,
      actualFycOverride: (map['actualFycOverride'] as num?)?.toDouble(),
      recBYB: (map['recBYB'] as num?)?.toInt() ?? 0,
      recTraining: (map['recTraining'] as num?)?.toInt() ?? 0,
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  factory DashboardSettingsModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    if (!snap.exists) return const DashboardSettingsModel();
    return DashboardSettingsModel.fromMap(snap.data() ?? const {});
  }

  Map<String, dynamic> toMap() {
    return {
      'targetFyc': targetFyc,
      'actualFycOverride': actualFycOverride,
      'recBYB': recBYB,
      'recTraining': recTraining,
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  DashboardSettingsModel copyWith({
    double? targetFyc,
    double? actualFycOverride,
    int? recBYB,
    int? recTraining,
  }) {
    return DashboardSettingsModel(
      targetFyc: targetFyc ?? this.targetFyc,
      actualFycOverride: actualFycOverride ?? this.actualFycOverride,
      recBYB: recBYB ?? this.recBYB,
      recTraining: recTraining ?? this.recTraining,
      updatedAt: updatedAt,
    );
  }

  @override
  List<Object?> get props => [targetFyc, actualFycOverride, recBYB, recTraining];
}
