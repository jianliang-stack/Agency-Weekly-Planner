import '../models/report_data.dart';
import 'export_service_interface.dart';

/// Fallback branch for the conditional export in export_service.dart — never
/// actually reached on web (dart.library.html) or mobile/desktop
/// (dart.library.io), which cover every Flutter target this app builds for.
ExportService createExportService() => _UnsupportedExportService();

class _UnsupportedExportService implements ExportService {
  @override
  Future<void> exportCsv(ReportData data, {required String fileNamePrefix}) {
    throw UnsupportedError('No report export implementation for this platform.');
  }

  @override
  Future<void> printReport(ReportData data) {
    throw UnsupportedError('No report export implementation for this platform.');
  }
}
