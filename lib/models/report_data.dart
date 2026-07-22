/// Single source of truth for a report's content — built once by
/// ReportService, then rendered three ways (on-screen dialog table, CSV
/// export, print HTML) instead of the original's three separately
/// hand-built strings per report type.
class ReportData {
  final String title;
  final List<String> summaryLines;
  final List<String> columns;
  final List<List<String>> rows;

  const ReportData({
    required this.title,
    this.summaryLines = const [],
    required this.columns,
    required this.rows,
  });

  bool get isEmpty => rows.isEmpty;
}
