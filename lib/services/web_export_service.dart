// Web-only: this app targets Flutter Web, so dart:html is used directly for
// the same CSV-download / print-preview behavior as the original's
// Blob+AnchorElement export and window.open() print flow. document.write()
// is no longer exposed by dart:html (removed along with its web-platform
// deprecation), so the print window is populated via a Blob URL instead.
import 'dart:convert';
import 'dart:html' as html;

import 'package:csv/csv.dart';

import '../models/report_data.dart';
import 'export_service_interface.dart';

ExportService createExportService() => WebExportService();

class WebExportService implements ExportService {
  @override
  Future<void> exportCsv(ReportData data, {required String fileNamePrefix}) async {
    final csvString = const ListToCsvConverter().convert([data.columns, ...data.rows]);
    final blob = html.Blob([utf8.encode(csvString)], 'text/csv;charset=utf-8');
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.AnchorElement(href: url)
      ..setAttribute('download', '${fileNamePrefix}_export.csv')
      ..click();
    html.Url.revokeObjectUrl(url);
  }

  @override
  Future<void> printReport(ReportData data) async {
    final printWindow = html.window.open('', '_blank') as html.Window;
    final blob = html.Blob([_buildPrintHtml(data)], 'text/html');
    final url = html.Url.createObjectUrlFromBlob(blob);
    printWindow.onLoad.listen((_) {
      printWindow.print();
      html.Url.revokeObjectUrl(url);
    });
    printWindow.location.href = url;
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

  // Original built HTML via raw string interpolation into innerHTML/document.write
  // with no escaping — a stored-XSS opening for any client name, remark, or
  // occupation containing "<script>" etc. Escaping here closes that gap.
  String _escape(String s) =>
      s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');
}
