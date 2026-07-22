import 'dart:io';

import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../models/report_data.dart';
import 'export_service_interface.dart';

ExportService createExportService() => MobileExportService();

/// Mobile/desktop report export: writes to the app's own temp directory
/// (path_provider — no storage permission needed) and hands off to the OS
/// share sheet (share_plus). There's no in-app print preview here (that would
/// need a dedicated printing package); "Print" instead shares the same HTML
/// the web version would open in a print window, so the user can open it in
/// a browser/PDF app and print from there.
class MobileExportService implements ExportService {
  @override
  Future<void> exportCsv(ReportData data, {required String fileNamePrefix}) async {
    final csvString = const ListToCsvConverter().convert([data.columns, ...data.rows]);
    final file = await _writeTempFile('${fileNamePrefix}_export.csv', csvString);
    await Share.shareXFiles([XFile(file.path)], text: data.title);
  }

  @override
  Future<void> printReport(ReportData data) async {
    final file = await _writeTempFile('${_slug(data.title)}_report.html', _buildPrintHtml(data));
    await Share.shareXFiles(
      [XFile(file.path)],
      subject: data.title,
      text: 'Open this file and use your browser/app\'s Print option.',
    );
  }

  Future<File> _writeTempFile(String fileName, String contents) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$fileName');
    return file.writeAsString(contents);
  }

  String _buildPrintHtml(ReportData data) {
    final headerCells = data.columns.map((c) => '<th>${_escape(c)}</th>').join();
    final bodyRows = data.rows
        .map((row) => '<tr>${row.map((cell) => '<td>${_escape(cell)}</td>').join()}</tr>')
        .join();
    final summary = data.summaryLines.map((l) => '<p>${_escape(l)}</p>').join();
    final title = _escape(data.title);
    return '''
<html>
<head>
  <title>$title</title>
  <style>
    body { font-family: sans-serif; padding: 30px; }
    table { width: 100%; border-collapse: collapse; }
    th, td { border: 1px solid #ddd; padding: 8px; text-align: left; }
    th { background: #f4f4f4; }
  </style>
</head>
<body>
  <h2>$title</h2>
  $summary
  <table><thead><tr>$headerCells</tr></thead><tbody>$bodyRows</tbody></table>
</body>
</html>
''';
  }

  String _slug(String s) => s.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');

  String _escape(String s) =>
      s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
}
