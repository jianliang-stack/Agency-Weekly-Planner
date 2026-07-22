import 'package:flutter/material.dart';

import '../models/report_data.dart';
import '../services/export_service.dart';
import '../theme/app_theme.dart';

/// Flutter replacement for the original's single #reportModal — every
/// "Save & Report" button across the 4 modules opens this with a different
/// ReportData payload.
Future<void> showReportDialog(BuildContext context, ReportData data) {
  return showDialog(context: context, builder: (context) => ReportDialog(data: data));
}

class ReportDialog extends StatelessWidget {
  final ReportData data;
  const ReportDialog({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final exportService = createExportService();

    return Dialog(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640, maxHeight: 620),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                data.title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const Divider(height: 24),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final line in data.summaryLines)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(line, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      if (data.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            'No valid system tracking metrics recorded to populate this report.',
                            style: TextStyle(color: AppColors.textMuted),
                          ),
                        )
                      else
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: DataTable(
                            headingRowColor: WidgetStateProperty.all(const Color(0xFFF8FAFC)),
                            columns: [for (final c in data.columns) DataColumn(label: Text(c))],
                            rows: [
                              for (final row in data.rows)
                                DataRow(cells: [for (final cell in row) DataCell(Text(cell))]),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const Divider(height: 24),
              Row(
                children: [
                  IconButton.outlined(
                    onPressed: () => exportService.printReport(data),
                    icon: const Icon(Icons.print_outlined),
                    tooltip: 'Print Report',
                  ),
                  const SizedBox(width: 10),
                  IconButton.outlined(
                    onPressed: data.isEmpty
                        ? null
                        : () => exportService.exportCsv(data, fileNamePrefix: _slug(data.title)),
                    icon: const Icon(Icons.file_download_outlined, color: AppColors.successText),
                    tooltip: 'Export to CSV',
                  ),
                  const Spacer(),
                  ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Close Report'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _slug(String title) => title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
}
