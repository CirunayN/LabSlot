import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../../core/models/labslot_models.dart';
import '../../../core/providers/labslot_controller.dart';
import '../../../core/theme/app_theme.dart';

class AdminAccreditationReportsTab extends ConsumerStatefulWidget {
  const AdminAccreditationReportsTab({super.key});

  @override
  ConsumerState<AdminAccreditationReportsTab> createState() =>
      _AdminAccreditationReportsTabState();
}

class _AdminAccreditationReportsTabState
    extends ConsumerState<AdminAccreditationReportsTab> {
  String _selectedRoomFilter = 'ALL';
  DateTime _startDate = DateTime.now().subtract(const Duration(days: 30));
  DateTime _endDate = DateTime.now();

  String _pdfSafe(String input) {
    return input
        .replaceAll('—', '-')
        .replaceAll('–', '-')
        .replaceAll('•', '-')
        .replaceAll('\u2018', "'")
        .replaceAll('\u2019', "'")
        .replaceAll('\u201C', '"')
        .replaceAll('\u201D', '"');
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2023, 1, 1),
      lastDate: DateTime(2035, 12, 31),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
        } else {
          _endDate = picked;
        }
      });
    }
  }

  Future<void> _exportPdfReport(AccreditationReport report) async {
    ref.read(labSlotProvider.notifier).logReportExport('PDF', report);
    final dateFmt = DateFormat('MMM d, yyyy');
    final doc = pw.Document();

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                _pdfSafe('LabSlot - Campus Laboratory Utilization Report'),
                style: pw.TextStyle(
                  fontSize: 16,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 6),
              pw.Text(
                _pdfSafe('Scope: ${report.scopeTitle}'),
                style: const pw.TextStyle(fontSize: 12),
              ),
              pw.Text(
                _pdfSafe(
                  'Audit Period: ${dateFmt.format(report.startDate)} to ${dateFmt.format(report.endDate)}',
                ),
                style: const pw.TextStyle(fontSize: 11),
              ),
              pw.Divider(height: 24),
              pw.Text(
                '1. Core Laboratory Utilization Metrics',
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 8),
              pw.TableHelper.fromTextArray(
                headers: const ['Utilization Metric', 'Recorded Value'],
                data: [
                  [
                    'Completed Student Workstation Sessions',
                    '${report.totalSessionsCompleted}',
                  ],
                  [
                    'Total Student Seated Hours',
                    '${report.totalSeatedHours} hrs',
                  ],
                  [
                    'Laboratory Utilization Rate',
                    '${report.utilizationRatePercent.toStringAsFixed(1)}%',
                  ],
                  [
                    'Expired Ghost-Slots Auto-Released (10-Min Rule)',
                    '${report.totalNoShowsAutoReleased}',
                  ],
                  [
                    'Defective PC Tickets (Resolved / Total)',
                    '${report.totalDefectsResolved} / ${report.totalDefectsReported}',
                  ],
                  [
                    'Mean Time to Repair (MTTR)',
                    '${report.averageRepairTurnaroundHours.toStringAsFixed(1)} hrs',
                  ],
                ],
              ),
              pw.SizedBox(height: 20),
              pw.Text(
                '2. Coursework Software Demand Breakdown',
                style: pw.TextStyle(
                  fontSize: 13,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 8),
              if (report.softwareDemandCounts.isEmpty)
                pw.Text('No software sessions recorded in this period.')
              else
                pw.TableHelper.fromTextArray(
                  headers: const [
                    'Coursework Software / IDE',
                    'Sessions Logged',
                  ],
                  data: [
                    for (final entry in report.softwareDemandCounts.entries)
                      [_pdfSafe(entry.key), '${entry.value}'],
                  ],
                ),
            ],
          );
        },
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: 'LabSlot_Utilization_Report.pdf',
    );
  }

  void _showCsvExportDialog(
    BuildContext context,
    AccreditationReport report,
  ) {
    ref.read(labSlotProvider.notifier).logReportExport('CSV', report);
    final rows = <List<dynamic>>[
      ['Metric / Category', 'Item', 'Value'],
      ['Summary', 'Scope', report.scopeTitle],
      ['Summary', 'Completed Sessions', report.totalSessionsCompleted],
      ['Summary', 'Total Seated Hours', report.totalSeatedHours],
      [
        'Summary',
        'Utilization Rate (%)',
        report.utilizationRatePercent.toStringAsFixed(2),
      ],
      [
        'Summary',
        'No-Show Auto-Released',
        report.totalNoShowsAutoReleased,
      ],
      [
        'Summary',
        'Average Repair Turnaround (Hrs)',
        report.averageRepairTurnaroundHours.toStringAsFixed(2),
      ],
      for (final e in report.softwareDemandCounts.entries)
        ['Coursework Software Demand', e.key, e.value],
      for (final r in report.roomSessionBreakdown.entries)
        ['Room Seated Hours', r.key, r.value],
    ];

    final csvString = rows
        .map(
          (row) => row
              .map((cell) => '"${cell.toString().replaceAll('"', '""')}"')
              .join(','),
        )
        .join('\n');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Laboratory Utilization CSV Export'),
        content: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 540),
            child: SelectableText(
              csvString,
              style: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 12,
                color: AppTheme.textPrimary,
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
          ElevatedButton.icon(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: csvString));
              Navigator.of(ctx).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('CSV audit data copied to clipboard!'),
                  backgroundColor: AppTheme.availableGreen,
                ),
              );
            },
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: const Text('Copy CSV'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final dateFmt = DateFormat('MMM d, yyyy');
    final isPhone = MediaQuery.sizeOf(context).width < 600;

    final validRoomFilter = _selectedRoomFilter == 'ALL' ||
            state.rooms.any((r) => r.id == _selectedRoomFilter)
        ? _selectedRoomFilter
        : 'ALL';

    AccreditationReport? report;
    String? validationError;
    try {
      final computed = controller.generateAccreditationReport(
        roomId: validRoomFilter,
        startDate: _startDate,
        endDate: _endDate,
      );
      if (!computed.hasRecords) {
        validationError =
            'Cannot generate report: Invalid date range or zero laboratory utilization records found for the selected period.';
      }
      report = computed;
    } catch (e) {
      validationError =
          'Cannot generate report: Invalid date range or zero laboratory utilization records found for the selected period.';
    }

    return SingleChildScrollView(
      padding: EdgeInsets.all(isPhone ? 14 : 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Filter Bento Header
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: AppTheme.bentoCard(radius: 22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Utilization Analytics & Reports',
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Period: ${dateFmt.format(_startDate)} to ${dateFmt.format(_endDate)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: isPhone ? double.infinity : 240,
                      ),
                      child: DropdownButtonFormField<String>(
                        key: ValueKey('report-scope-$validRoomFilter'),
                        initialValue: validRoomFilter,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Laboratory Scope',
                        ),
                        items: [
                          const DropdownMenuItem(
                            value: 'ALL',
                            child: Text('All Campus Laboratories'),
                          ),
                          for (final r in state.rooms)
                            DropdownMenuItem(
                              value: r.id,
                              child: Text(r.code),
                            ),
                        ],
                        onChanged: (v) {
                          if (v != null) {
                            setState(() => _selectedRoomFilter = v);
                          }
                        },
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('report-start-date-button'),
                      onPressed: () => _pickDate(isStart: true),
                      icon: const Icon(Icons.date_range_rounded, size: 18),
                      label: Text('Start: ${dateFmt.format(_startDate)}'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('report-end-date-button'),
                      onPressed: () => _pickDate(isStart: false),
                      icon: const Icon(Icons.event_rounded, size: 18),
                      label: Text('End: ${dateFmt.format(_endDate)}'),
                    ),
                    ElevatedButton.icon(
                      key: const Key('export-pdf-report-button'),
                      onPressed: (report != null && report.hasRecords)
                          ? () => _exportPdfReport(report!)
                          : null,
                      icon: const Icon(Icons.picture_as_pdf_rounded),
                      label: const Text('Export PDF'),
                    ),
                    OutlinedButton.icon(
                      key: const Key('export-csv-report-button'),
                      onPressed: (report != null && report.hasRecords)
                          ? () => _showCsvExportDialog(context, report!)
                          : null,
                      icon: const Icon(Icons.table_chart_outlined),
                      label: const Text('Export CSV'),
                    ),
                  ],
                ),
              ],
            ),
          ),

          if (validationError != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppTheme.warningBg,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppTheme.warningAmber.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    color: AppTheme.warningAmber,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      validationError,
                      key: const Key('report-validation-banner'),
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF92400E),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (report != null) ...[
            const SizedBox(height: 18),

            // KPI Bento Tiles
            GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: isPhone ? 2 : 4,
              childAspectRatio: isPhone ? 1.25 : 1.55,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              children: [
                _kpiCard(
                  isPhone: isPhone,
                  title: 'Completed Sessions',
                  value: '${report.totalSessionsCompleted}',
                  subtitle: '${report.totalSeatedHours} Seated Hrs',
                  icon: Icons.check_circle_outline,
                  color: AppTheme.availableGreen,
                  tint: AppTheme.availableBg,
                ),
                _kpiCard(
                  isPhone: isPhone,
                  title: 'Utilization Rate',
                  value:
                      '${report.utilizationRatePercent.toStringAsFixed(1)}%',
                  subtitle:
                      'of ${report.totalAvailableRoomHours} PC hrs',
                  icon: Icons.insights_rounded,
                  color: AppTheme.primaryBlue,
                  tint: const Color(0xFFEFF6FF),
                ),
                _kpiCard(
                  isPhone: isPhone,
                  title: 'Mean Repair Time',
                  value:
                      '${report.averageRepairTurnaroundHours.toStringAsFixed(1)} hrs',
                  subtitle:
                      '${report.totalDefectsResolved}/${report.totalDefectsReported} Resolved',
                  icon: Icons.build_circle_outlined,
                  color: AppTheme.primaryIndigo,
                  tint: const Color(0xFFEEF2FF),
                ),
                _kpiCard(
                  isPhone: isPhone,
                  title: 'Auto-Released',
                  value: '${report.totalNoShowsAutoReleased}',
                  subtitle: '10-Min Grace Rule',
                  icon: Icons.timer_off_outlined,
                  color: AppTheme.warningAmber,
                  tint: AppTheme.warningBg,
                ),
              ],
            ),

            const SizedBox(height: 20),

            Wrap(
              spacing: 18,
              runSpacing: 18,
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isPhone ? double.infinity : 460,
                  ),
                  child: Container(
                    padding: EdgeInsets.all(isPhone ? 16 : 22),
                    decoration: AppTheme.bentoCard(radius: 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Coursework Software Demand',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (report.softwareDemandCounts.isEmpty)
                          const Text(
                            'No software sessions recorded yet.',
                            style: TextStyle(color: AppTheme.textSecondary),
                          )
                        else
                          for (final entry
                              in report.softwareDemandCounts.entries)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: Text(
                                      entry.key,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    flex: 4,
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(6),
                                      child: LinearProgressIndicator(
                                        value: (entry.value /
                                                (report.totalSessionsCompleted ==
                                                        0
                                                    ? 1
                                                    : report
                                                        .totalSessionsCompleted))
                                            .clamp(0.05, 1.0),
                                        minHeight: 8,
                                        backgroundColor: AppTheme.borderSubtle,
                                        valueColor:
                                            const AlwaysStoppedAnimation(
                                          AppTheme.primaryBlue,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '${entry.value} sessions',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primaryBlue,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isPhone ? double.infinity : 460,
                  ),
                  child: Container(
                    padding: EdgeInsets.all(isPhone ? 16 : 22),
                    decoration: AppTheme.bentoCard(radius: 22),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Seated Hours by Laboratory Room',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (report.roomSessionBreakdown.isEmpty)
                          const Text(
                            'No laboratory rooms configured yet.',
                            style: TextStyle(color: AppTheme.textSecondary),
                          )
                        else
                          for (final entry
                              in report.roomSessionBreakdown.entries)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      entry.key,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.textPrimary,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    '${entry.value} seated hrs logged',
                                    style: const TextStyle(
                                      color: AppTheme.availableGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],

          if (state.maintenanceTickets.isNotEmpty) ...[
            const SizedBox(height: 22),
            Text(
              'Hardware Defect & Maintenance Logs (${state.maintenanceTickets.where((t) => !t.isResolved).length} Active)',
              style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            for (final t in state.maintenanceTickets.take(8))
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: AppTheme.bentoCard(
                  borderColor: t.isResolved
                      ? null
                      : AppTheme.warningAmber.withValues(alpha: 0.45),
                  radius: 18,
                ),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: t.isResolved
                          ? AppTheme.availableBg
                          : AppTheme.warningBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      t.isResolved
                          ? Icons.check_circle_outline_rounded
                          : Icons.report_problem_outlined,
                      color: t.isResolved
                          ? AppTheme.availableGreen
                          : AppTheme.warningAmber,
                      size: 19,
                    ),
                  ),
                  title: Text(
                    '${t.roomName} • ${t.stationNumber} (${t.issueCategory})',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    t.isResolved
                        ? 'Resolved by ${t.resolvedByName ?? "Staff"}: ${t.repairNotes ?? "Repaired"}'
                        : 'Quarantined • Reported by ${t.reportedByName} • Last user: ${t.lastUserName ?? "N/A"}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),
          ],

          if (state.auditLogs.isNotEmpty) ...[
            const SizedBox(height: 22),
            const Text(
              'Recent System Audit Logs',
              style: TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: AppTheme.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            for (final log in state.auditLogs.take(8))
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: AppTheme.bentoCard(radius: 18),
                child: ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.fact_check_outlined,
                      color: AppTheme.primaryBlue,
                      size: 19,
                    ),
                  ),
                  title: Text(
                    '${log.action} • ${log.actorName}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    log.details,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _kpiCard({
    required bool isPhone,
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Color tint,
  }) {
    return Container(
      padding: EdgeInsets.all(isPhone ? 12 : 16),
      decoration: AppTheme.bentoCard(radius: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: isPhone ? 11 : 12,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: tint,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, color: color, size: isPhone ? 15 : 17),
              ),
            ],
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: isPhone ? 21 : 24,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
