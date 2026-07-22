import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/dashboard_settings_model.dart';
import '../services/firestore_paths.dart';

class DashboardSettingsRepository {
  final FirestorePaths _paths;
  DashboardSettingsRepository({FirebaseFirestore? firestore})
      : _paths = FirestorePaths(firestore ?? FirebaseFirestore.instance);

  Stream<DashboardSettingsModel> watch(String uid) {
    return _paths.dashboardSettings(uid).snapshots().map(DashboardSettingsModel.fromSnapshot);
  }

  Future<void> save(String uid, DashboardSettingsModel settings) {
    return _paths.dashboardSettings(uid).set(settings.toMap(), SetOptions(merge: true));
  }
}
