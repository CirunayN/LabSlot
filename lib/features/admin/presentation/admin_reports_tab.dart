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
        .replaceAll('·', '-')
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

    showDialog<void>(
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

  void _showAllAuditLogsSheet(List<AuditLog> logs) {
    final fmt = DateFormat('MMM d · h:mm a');
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 22),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(ctx).height * 0.76,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'System audit logs (${logs.length})',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: logs.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, idx) =>
                        _AuditLogCard(log: logs[idx], fmt: fmt),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(labSlotProvider);
    final controller = ref.read(labSlotProvider.notifier);
    final slashFmt = DateFormat('MM/dd/yyyy');
    final logTimeFmt = DateFormat('MMM d · h:mm a');
    final isPhone = MediaQuery.sizeOf(context).width < 600;
    final horizontalPad = isPhone ? 16.0 : 24.0;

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

    final scopedStationCount = validRoomFilter == 'ALL'
        ? state.stations.length
        : state.stations.where((s) => s.roomId == validRoomFilter).length;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        isPhone ? 14 : 20,
        horizontalPad,
        28,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 940),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Header
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    margin: const EdgeInsets.only(top: 4),
                    decoration: BoxDecoration(
                      color: AppTheme.violetSoft,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(
                      Icons.calendar_today_outlined,
                      color: AppTheme.primaryBlue,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'INSIGHTS & COMPLIANCE',
                          style: TextStyle(
                            fontSize: 11.2,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: AppTheme.primaryBlue,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Analytics & reports',
                          style: TextStyle(
                            fontSize: isPhone ? 25 : 29,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.8,
                            color: AppTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Monitor utilization and review system activity.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 18),

              // 2. Scope, Date Range & Export Bento Card (matching Admin Image 5)
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(isPhone ? 18 : 22),
                decoration: AppTheme.bentoCard(radius: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'LABORATORY SCOPE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppTheme.textMuted,
                      ),
                    ),
                    const SizedBox(height: 7),
                    DropdownButtonFormField<String>(
                      key: ValueKey('report-scope-$validRoomFilter'),
                      initialValue: validRoomFilter,
                      isExpanded: true,
                      items: [
                        const DropdownMenuItem(
                          value: 'ALL',
                          child: Text(
                            'All campus laboratories',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                        for (final r in state.rooms)
                          DropdownMenuItem(
                            value: r.id,
                            child: Text(
                              '${r.code} · ${r.name}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) {
                          setState(() => _selectedRoomFilter = v);
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'START DATE',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              const SizedBox(height: 6),
                              InkWell(
                                key: const Key('report-start-date-button'),
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _pickDate(isStart: true),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 13,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.cardElevated,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppTheme.borderSubtle,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          slashFmt.format(_startDate),
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                      ),
                                      const Icon(
                                        Icons.calendar_today_outlined,
                                        size: 15,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'END DATE',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6,
                                  color: AppTheme.textMuted,
                                ),
                              ),
                              const SizedBox(height: 6),
                              InkWell(
                                key: const Key('report-end-date-button'),
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _pickDate(isStart: false),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 13,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppTheme.cardElevated,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: AppTheme.borderSubtle,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          slashFmt.format(_endDate),
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w700,
                                            color: AppTheme.textPrimary,
                                          ),
                                        ),
                                      ),
                                      const Icon(
                                        Icons.calendar_today_outlined,
                                        size: 15,
                                        color: AppTheme.textSecondary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            key: const Key('export-pdf-report-button'),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: (report != null && report.hasRecords)
                                ? () => _exportPdfReport(report!)
                                : null,
                            icon: const Icon(
                              Icons.calendar_today_outlined,
                              size: 17,
                            ),
                            label: const Text('Export PDF'),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            key: const Key('export-csv-report-button'),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                            onPressed: (report != null && report.hasRecords)
                                ? () => _showCsvExportDialog(context, report!)
                                : null,
                            icon: const Icon(Icons.grid_view_outlined, size: 17),
                            label: const Text('Export CSV'),
                          ),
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

                // 3. 2x2 KPI Bento Grid
                GridView.count(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: isPhone ? 1.48 : 2.2,
                  children: [
                    _ReportKpiBentoTile(
                      eyebrow: 'COMPLETED SESSIONS',
                      value: '${report.totalSessionsCompleted}',
                      valueColor: AppTheme.textPrimary,
                      subtitle: '${report.totalSeatedHours} seated hours',
                    ),
                    _ReportKpiBentoTile(
                      eyebrow: 'UTILIZATION RATE',
                      value:
                          '${report.utilizationRatePercent.toStringAsFixed(0)}%',
                      valueColor: const Color(0xFF2563EB),
                      subtitle: 'Across $scopedStationCount workstations',
                    ),
                    _ReportKpiBentoTile(
                      eyebrow: 'MEAN REPAIR TIME',
                      value:
                          '${report.averageRepairTurnaroundHours.toStringAsFixed(1)}h',
                      valueColor: AppTheme.primaryBlue,
                      subtitle:
                          '${report.totalDefectsResolved} issues resolved',
                    ),
                    _ReportKpiBentoTile(
                      eyebrow: 'AUTO-RELEASED',
                      value: '${report.totalNoShowsAutoReleased}',
                      valueColor: AppTheme.warningAmber,
                      subtitle: '10-minute grace rule',
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // 4. Software Demand Card
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(isPhone ? 20 : 24),
                  decoration: AppTheme.bentoCard(radius: 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Software demand',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'Sessions by requested coursework tool.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (report.softwareDemandCounts.isEmpty)
                        const Text(
                          'No software sessions recorded in this period.',
                          style: TextStyle(color: AppTheme.textSecondary),
                        )
                      else
                        for (final entry
                            in report.softwareDemandCounts.entries) ...[
                          Builder(
                            builder: (_) {
                              final total = report!.totalSessionsCompleted == 0
                                  ? 1
                                  : report.totalSessionsCompleted;
                              final ratio = (entry.value / total).clamp(
                                0.06,
                                1.0,
                              );
                              final pct = ((entry.value / total) * 100).round();
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Row(
                                  children: [
                                    SizedBox(
                                      width: isPhone ? 102 : 140,
                                      child: Text(
                                        entry.key,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: AppTheme.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: ClipRRect(
                                        borderRadius: BorderRadius.circular(6),
                                        child: LinearProgressIndicator(
                                          value: ratio,
                                          minHeight: 7,
                                          backgroundColor:
                                              AppTheme.cardElevated,
                                          valueColor:
                                              const AlwaysStoppedAnimation(
                                                AppTheme.primaryBlue,
                                              ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    SizedBox(
                                      width: 36,
                                      child: Text(
                                        '$pct%',
                                        textAlign: TextAlign.right,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w800,
                                          color: AppTheme.primaryBlue,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ],
                    ],
                  ),
                ),

                const SizedBox(height: 22),

                // 5. Recent System Audit Logs
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Recent system audit logs',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Latest administrator and staff activity.',
                            style: TextStyle(
                              fontSize: 12.4,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (state.auditLogs.length > 4)
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 9,
                          ),
                          minimumSize: Size.zero,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () =>
                            _showAllAuditLogsSheet(state.auditLogs),
                        child: const Text(
                          'View all',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                if (state.auditLogs.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: AppTheme.bentoCard(radius: 22),
                    child: const Center(
                      child: Text(
                        'No audit events recorded yet.',
                        style: TextStyle(color: AppTheme.textSecondary),
                      ),
                    ),
                  )
                else
                  for (final log in state.auditLogs.take(6))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _AuditLogCard(log: log, fmt: logTimeFmt),
                    ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ReportKpiBentoTile extends StatelessWidget {
  final String eyebrow;
  final String value;
  final Color valueColor;
  final String subtitle;

  const _ReportKpiBentoTile({
    required this.eyebrow,
    required this.value,
    required this.valueColor,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.bentoCard(radius: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            eyebrow,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.8,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.5,
              color: AppTheme.textMuted,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.7,
              color: valueColor,
            ),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11.2,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuditLogCard extends StatelessWidget {
  final AuditLog log;
  final DateFormat fmt;

  const _AuditLogCard({required this.log, required this.fmt});

  IconData _iconForAction(String action) {
    final up = action.toUpperCase();
    if (up.contains('REPORT')) return Icons.calendar_today_outlined;
    if (up.contains('ROLE') || up.contains('USER') || up.contains('PROFILE')) {
      return Icons.person_outline_rounded;
    }
    if (up.contains('MAINT') || up.contains('DEFECT') || up.contains('PC')) {
      return Icons.settings_outlined;
    }
    return Icons.fact_check_outlined;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.bentoCard(radius: 20),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppTheme.violetSoft,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              _iconForAction(log.action),
              size: 19,
              color: AppTheme.primaryBlue,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log.action,
                  style: const TextStyle(
                    fontSize: 12.8,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  log.details,
                  style: const TextStyle(
                    fontSize: 12.2,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${log.actorName} · ${fmt.format(log.createdAt)}',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
