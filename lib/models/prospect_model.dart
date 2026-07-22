import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';

/// Maps to `users/{uid}/prospects/{prospectId}`.
/// Field names mirror the p_* form inputs in the original Project 100 form.
class ProspectModel extends Equatable {
  final String id;
  final String title;
  final String name;
  final String code;
  final String tel;
  final String source;
  final String age;
  final String marital;
  final String occ;
  final num income;
  final String known;
  final String close;
  final String potential; // 'High' | 'Medium' | 'Low' — manually chosen at creation time
  final String stage; // one of ProspectModel.stages
  final bool favorite;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// New Lead -> Contacted -> Qualified -> Proposal Sent -> Converted.
  static const List<String> stages = ['New Lead', 'Contacted', 'Qualified', 'Proposal Sent', 'Converted'];
  static const String kConverted = 'Converted';

  const ProspectModel({
    this.id = '',
    required this.title,
    required this.name,
    required this.code,
    required this.tel,
    required this.source,
    required this.age,
    required this.marital,
    required this.occ,
    required this.income,
    required this.known,
    required this.close,
    required this.potential,
    this.stage = 'New Lead',
    this.favorite = false,
    this.createdAt,
    this.updatedAt,
  });

  bool get isHighPotential => potential == 'High';
  bool get isCustomer => stage == kConverted;

  factory ProspectModel.fromMap(String id, Map<String, dynamic> map) {
    // Legacy docs only carry a 'status' field ('prospect' | 'customer');
    // fold that into the new stage funnel so nothing regresses on read.
    final legacyStatus = map['status'] as String?;
    final defaultStage = legacyStatus == 'customer' ? kConverted : 'New Lead';
    return ProspectModel(
      id: id,
      title: map['title'] as String? ?? '',
      name: map['name'] as String? ?? '',
      code: map['code'] as String? ?? '',
      tel: map['tel'] as String? ?? '',
      source: map['source'] as String? ?? '',
      age: map['age'] as String? ?? '',
      marital: map['marital'] as String? ?? '',
      occ: map['occ'] as String? ?? '',
      income: map['income'] as num? ?? 0,
      known: map['known'] as String? ?? '',
      close: map['close'] as String? ?? '',
      potential: map['potential'] as String? ?? 'Low',
      stage: map['stage'] as String? ?? defaultStage,
      favorite: map['favorite'] as bool? ?? false,
      createdAt: (map['createdAt'] as Timestamp?)?.toDate(),
      updatedAt: (map['updatedAt'] as Timestamp?)?.toDate(),
    );
  }

  factory ProspectModel.fromSnapshot(DocumentSnapshot<Map<String, dynamic>> snap) {
    return ProspectModel.fromMap(snap.id, snap.data() ?? const {});
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'name': name,
      'code': code,
      'tel': tel,
      'source': source,
      'age': age,
      'marital': marital,
      'occ': occ,
      'income': income,
      'known': known,
      'close': close,
      'potential': potential,
      'stage': stage,
      'favorite': favorite,
      'createdAt': createdAt != null ? Timestamp.fromDate(createdAt!) : FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    };
  }

  ProspectModel copyWith({String? potential, String? stage, bool? favorite}) {
    return ProspectModel(
      id: id,
      title: title,
      name: name,
      code: code,
      tel: tel,
      source: source,
      age: age,
      marital: marital,
      occ: occ,
      income: income,
      known: known,
      close: close,
      potential: potential ?? this.potential,
      stage: stage ?? this.stage,
      favorite: favorite ?? this.favorite,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  @override
  List<Object?> get props =>
      [id, title, name, code, tel, source, age, marital, occ, income, known, close, potential, stage, favorite];
}
