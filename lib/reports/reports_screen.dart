import 'dart:io';
import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:open_file/open_file.dart';
import 'package:path/path.dart' as p;
import '../execution/models/execution_result.dart';
import '../services/workspace_service.dart';
import 'test_details_screen.dart';
import 'report_comparison_screen.dart';
import 'widgets/pass_rate_indicator.dart';
import 'widgets/results_barchart.dart';
import 'widgets/summary_cards.dart';

class ReportsScreen extends StatefulWidget {
  final String? projectPath;
  final ExecutionResult? initialResult;

  const ReportsScreen({super.key, this.projectPath, this.initialResult})
    : assert(
        projectPath != null || initialResult != null,
        'Either projectPath or initialResult must be provided',
      );

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ExecutionResult? result;
  List<ExecutionResult> executions = [];
  final List<ExecutionResult> _selectedForComparison = [];
  ValueNotifier<ExecutionResult?>? projectNotifier;
  late String _effectiveProjectPath;

  @override
  void initState() {
    super.initState();
    _effectiveProjectPath =
        widget.projectPath ?? widget.initialResult!.projectPath;
    // Listen to WorkspaceService for updates
    projectNotifier = WorkspaceService.getNotifier(_effectiveProjectPath);
    projectNotifier?.addListener(_loadData);
    _loadData();
  }

  @override
  void dispose() {
    projectNotifier?.removeListener(_loadData);
    super.dispose();
  }

  void _loadData() {
    setState(() {
      // If an initial result is passed, use it. Otherwise, get the latest.
      result =
          widget.initialResult ??
          WorkspaceService.getLastExecutionForProject(_effectiveProjectPath);

      // Always load the full history for the project.
      executions = WorkspaceService.getExecutionsForProject(
        _effectiveProjectPath,
      );
    });
  }

  void _clearHistory() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear History'),
        content: const Text(
          'Are you sure you want to clear all execution history for this project?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              WorkspaceService.clearHistory(_effectiveProjectPath);
            },
            child: const Text('Clear', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (result == null) {
      return Scaffold(
        appBar: AppBar(title: const Text("Test Report Dashboard")),
        body: const Center(child: Text("No execution history yet.")),
      );
    }

    final passPercent = result!.totalTests == 0
        ? 0.0
        : result!.passed / result!.totalTests;

    final bool isHistoricalView = widget.initialResult != null;
    String appBarTitle = "Test Report Dashboard";
    if (isHistoricalView) {
      String dateStr = "";
      try {
        final date = DateTime.parse(result!.timestamp);
        dateStr =
            " (${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')})";
      } catch (_) {}
      appBarTitle = "Execution Report$dateStr";
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(appBarTitle),
        centerTitle: true,
        actions: [
          if (!isHistoricalView) ...[
            IconButton(
              icon: const Icon(Icons.compare_arrows),
              tooltip: "Compare Selected",
              onPressed: _selectedForComparison.length == 2
                  ? _navigateToComparison
                  : null,
            ),
            IconButton(
              icon: const Icon(Icons.delete_sweep),
              tooltip: "Clear History",
              onPressed: _clearHistory,
            ),
          ],
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: "Refresh",
            onPressed: _loadData,
          ),
          IconButton(
            icon: const Icon(Icons.description),
            tooltip: "Export as Word",
            onPressed: () => _exportWord(result!),
          ),
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: "Export PDF",
            onPressed: () => _exportPdf(result!),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // SUMMARY CARDS
            SummaryCards(result: result!),
            const SizedBox(height: 40),

            // BAR CHART
            ResultsBarChart(result: result!),
            const SizedBox(height: 40),

            // PASS RATE
            PassRateIndicator(result: result!),
            const SizedBox(height: 40),

            // EXECUTION TREND
            if (!isHistoricalView && executions.length > 1) ...[
              const Text(
                "Execution Trend",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 200,
                child: LineChart(
                  LineChartData(
                    minY: 0,
                    maxY: executions
                        .map((e) => e.totalTests)
                        .reduce((a, b) => a > b ? a : b)
                        .toDouble(),
                    titlesData: FlTitlesData(
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: true),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(showTitles: true),
                      ),
                    ),
                    borderData: FlBorderData(show: true),
                    lineBarsData: [
                      LineChartBarData(
                        spots: List.generate(executions.length, (index) {
                          final item = executions[index];
                          return FlSpot(
                            index.toDouble(),
                            item.passed.toDouble(),
                          );
                        }),
                        isCurved: true,
                        barWidth: 3,
                        color: Colors.green,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 40),
            ],

            // EXECUTION HISTORY
            if (!isHistoricalView && executions.isNotEmpty) ...[
              const Text(
                "Execution History",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: executions.length,
                itemBuilder: (context, index) {
                  // Show newest first
                  final reversedIndex = executions.length - 1 - index;
                  final exec = executions[reversedIndex];
                  final isSelected = exec == result;
                  final isSelectedForComparison = _selectedForComparison
                      .contains(exec);

                  String dateStr = exec.timestamp;
                  try {
                    final date = DateTime.parse(exec.timestamp);
                    dateStr =
                        "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}:${date.second.toString().padLeft(2, '0')}";
                  } catch (_) {}

                  return Card(
                    elevation: isSelected || isSelectedForComparison ? 3 : 1,
                    color: isSelectedForComparison
                        ? Colors.teal.shade50
                        : (isSelected ? Colors.blue.shade50 : Colors.white),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                      side: isSelected
                          ? const BorderSide(color: Colors.blue, width: 2)
                          : BorderSide.none,
                    ),
                    margin: const EdgeInsets.symmetric(vertical: 4),
                    child: ListTile(
                      onTap: () {
                        // Open a new screen for the selected historical execution
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                ReportsScreen(initialResult: exec),
                          ),
                        );
                      },
                      leading: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Checkbox(
                            value: isSelectedForComparison,
                            onChanged: (_) {
                              setState(() {
                                if (isSelectedForComparison) {
                                  _selectedForComparison.remove(exec);
                                } else {
                                  if (_selectedForComparison.length < 2) {
                                    _selectedForComparison.add(exec);
                                  } else {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'You can only compare two executions at a time.',
                                        ),
                                        duration: Duration(seconds: 2),
                                      ),
                                    );
                                  }
                                }
                              });
                            },
                          ),
                          Icon(
                            exec.failed > 0 ? Icons.cancel : Icons.check_circle,
                            color: exec.failed > 0 ? Colors.red : Colors.green,
                          ),
                        ],
                      ),
                      title: Text(
                        "${p.basename(exec.projectPath)} - Run #${reversedIndex + 1}",
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(dateStr, style: const TextStyle(fontSize: 12)),
                          const SizedBox(height: 4),
                          Text(
                            "Total: ${exec.totalTests} | Passed: ${exec.passed} | Failed: ${exec.failed} | Skipped: ${exec.skipped}",
                            style: const TextStyle(
                              fontWeight: FontWeight.w500,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      trailing: isSelected
                          ? const Icon(
                              Icons.visibility,
                              color: Colors.blue,
                              semanticLabel: 'Currently viewing',
                            )
                          : null,
                    ),
                  );
                },
              ),
              const SizedBox(height: 40),
            ],

            // TEST DETAILS
            const Text(
              "Test Details",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            ...result!.testResults.map(
              (test) => Card(
                elevation: 3,
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TestDetailsScreen(test: test),
                      ),
                    );
                  },
                  leading: Icon(
                    test.status.toLowerCase() == 'passed'
                        ? Icons.check_circle
                        : test.status.toLowerCase() == 'failed'
                        ? Icons.cancel
                        : Icons.skip_next,
                    color: test.status.toLowerCase() == 'passed'
                        ? Colors.green
                        : test.status.toLowerCase() == 'failed'
                        ? Colors.red
                        : Colors.orange,
                  ),
                  title: Text(
                    test.name,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: test.error != null
                      ? const Text(
                          "Tap to view stacktrace",
                          style: TextStyle(color: Colors.red),
                        )
                      : const Text("Executed successfully"),
                  trailing: Text(
                    "${test.duration.toStringAsFixed(2)}s",
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// PDF export: saves to Desktop and opens using open_file
  Future<void> _exportPdf(ExecutionResult result) async {
    try {
      final pdf = pw.Document();

      pdf.addPage(
        pw.Page(
          build: (context) => pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text("Test Report", style: pw.TextStyle(fontSize: 24)),
              pw.SizedBox(height: 20),
              pw.Text("Total: ${result.totalTests}"),
              pw.Text("Passed: ${result.passed}"),
              pw.Text("Failed: ${result.failed}"),
              pw.Text("Skipped: ${result.skipped}"),
              pw.SizedBox(height: 20),
              pw.Text("Test Details:", style: pw.TextStyle(fontSize: 18)),
              ...result.testResults.map(
                (t) => pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      "${t.name} - ${t.status.toUpperCase()} (${t.duration.toStringAsFixed(2)}s)",
                    ),
                    if (t.error != null) pw.Text("Error: ${t.error}"),
                    pw.SizedBox(height: 5),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

      final desktopDir = Directory(
        'C:\\Users\\${Platform.environment['USERNAME']}\\Desktop',
      );
      final file = File(
        '${desktopDir.path}\\TestReport_${DateTime.now().millisecondsSinceEpoch}.pdf',
      );
      await file.writeAsBytes(await pdf.save());

      debugPrint("PDF saved at ${file.path}");

      await OpenFile.open(file.path);
    } catch (e) {
      debugPrint("PDF export failed: $e");
    }
  }

  /// Word export: saves a simple .doc file to Desktop and opens it.
  /// For a true .docx file, a package like `docx_template` would be needed.
  Future<void> _exportWord(ExecutionResult result) async {
    try {
      final buffer = StringBuffer();

      buffer.writeln('Test Report');
      buffer.writeln('=' * 20);
      buffer.writeln('Project: ${p.basename(result.projectPath)}');
      buffer.writeln('Timestamp: ${result.timestamp}');
      buffer.writeln();
      buffer.writeln('Summary');
      buffer.writeln('-' * 20);
      buffer.writeln('Total Tests: ${result.totalTests}');
      buffer.writeln('Passed: ${result.passed}');
      buffer.writeln('Failed: ${result.failed}');
      buffer.writeln('Skipped: ${result.skipped}');
      buffer.writeln();
      buffer.writeln('Test Details');
      buffer.writeln('-' * 20);

      if (result.testResults.isEmpty) {
        buffer.writeln('No individual test results were parsed.');
        buffer.writeln(
          'This can happen if the test output format is not recognized.',
        );
      } else {
        for (final test in result.testResults) {
          buffer.writeln(
            '${test.name} - ${test.status.toUpperCase()} (${test.duration.toStringAsFixed(2)}s)',
          );
          if (test.error != null && test.error!.isNotEmpty) {
            buffer.writeln('  Error: ${test.error}');
          }
          buffer.writeln();
        }
      }

      final desktopDir = Directory(
        'C:\\Users\\${Platform.environment['USERNAME']}\\Desktop',
      );
      if (!await desktopDir.exists()) {
        await desktopDir.create(recursive: true);
      }

      final file = File(
        '${desktopDir.path}\\TestReport_${DateTime.now().millisecondsSinceEpoch}.doc',
      );
      await file.writeAsString(buffer.toString());

      debugPrint("Word document saved at ${file.path}");

      await OpenFile.open(file.path);
    } catch (e) {
      debugPrint("Word export failed: $e");
    }
  }

  void _navigateToComparison() {
    if (_selectedForComparison.length != 2) return;
    // Sort to be consistent
    _selectedForComparison.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ReportComparisonScreen(
          result1: _selectedForComparison[0],
          result2: _selectedForComparison[1],
        ),
      ),
    );
  }
}
