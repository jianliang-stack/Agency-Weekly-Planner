import '../models/report_data.dart';

/// Implemented once per platform — see export_service.dart's conditional
/// export: web uses dart:html (Blob download / print-window), mobile and
/// desktop use path_provider + share_plus so exporting/printing a report
/// never touches raw external storage (no WRITE_EXTERNAL_STORAGE prompts,
/// no permission crashes).
abstract class ExportService {
  Future<void> exportCsv(ReportData data, {required String fileNamePrefix});
  Future<void> printReport(ReportData data);
}
