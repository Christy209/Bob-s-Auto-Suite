import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../execution/models/execution_result.dart';
import 'package:file_picker/file_picker.dart';

/// A screen that displays the detailed results of a single test execution.
class ExecutionReportScreen extends StatelessWidget {
  final ExecutionResult execution;

  const ExecutionReportScreen({super.key, required this.execution});

  Future<void> _handleExport(BuildContext context) async {
    try {
      // 1. Generate pretty-printed JSON content
      final jsonReport =
          const JsonEncoder.withIndent('  ').convert(execution.toJson());

      // 2. Suggest a filename based on the execution timestamp
      final timestamp = DateTime.parse(execution.timestamp!);
      final fileName =
          'execution-report-${DateFormat('yyyy-MM-dd_HH-mm-ss').format(timestamp)}.json';

      // 3. Use file_picker to open a "Save As" dialog
      String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'Save Execution Report',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: ['json'],
      );

      // 4. If the user selected a path, write the file
      if (outputPath != null) {
        final file = File(outputPath);
        await file.writeAsString(jsonReport);

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Report exported successfully to $outputPath'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error exporting report: $e'),
              backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
            'Execution Report - ${DateFormat.yMMMd().add_jm().format(DateTime.parse(execution.timestamp!))}',
            style: const TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.download),
            tooltip: 'Export Report',
            onPressed: () => _handleExport(context),
          ),
          const SizedBox(width: 16),
        ],
      ),
      backgroundColor: const Color(0xFFF4F6FA),
      body: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          _buildSummarySection(),
          const SizedBox(height: 24),
          _buildTestResultsSection(),
        ],
      ),
    );
  }

  /// Builds the top card showing the summary counts.
  Widget _buildSummarySection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Summary',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const Divider(height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildSummaryItem('Total', execution.totalTests, Colors.blue),
                _buildSummaryItem('Passed', execution.passed, Colors.green),
                _buildSummaryItem('Failed', execution.failed, Colors.red),
                _buildSummaryItem('Skipped', execution.skipped, Colors.orange),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryItem(String title, int count, Color color) {
    return Column(
      children: [
        Text(
          count.toString(),
          style: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            color: Colors.black54,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  /// Builds the card that lists individual test results.
  Widget _buildTestResultsSection() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Test Details',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            if (execution.testResults.isEmpty)
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Text('No individual test results were recorded.'),
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: execution.testResults.length,
                separatorBuilder: (context, index) => const Divider(),
                itemBuilder: (context, index) {
                  final test = execution.testResults[index];
                  return _buildTestResultTile(test);
                },
              ),
          ],
        ),
      ),
    );
  }

  /// Builds a single list tile for a test result.
  Widget _buildTestResultTile(TestResult test) {
    IconData icon;
    Color color;
    final status = test.status.toUpperCase();
    switch (status) {
      case 'PASS':
        icon = Icons.check_circle;
        color = Colors.green;
        break;
      case 'FAIL':
        icon = Icons.cancel;
        color = Colors.red;
        break;
      default:
        icon = Icons.skip_next;
        color = Colors.orange;
    }

    // Use a simple ListTile for passed/skipped tests without errors
    if (status != 'FAIL' || test.error == null || test.error!.trim().isEmpty) {
      return ListTile(
        leading: Icon(icon, color: color),
        title: Text(test.name, style: const TextStyle(fontWeight: FontWeight.w500)),
        trailing: Text(
          '${test.duration.toStringAsFixed(2)}s',
          style: const TextStyle(color: Colors.grey, fontSize: 13),
        ),
      );
    }

    // Use an expandable tile for failed tests to show the error log
    return ExpansionTile(
      leading: Icon(icon, color: color),
      title: Text(test.name, style: const TextStyle(fontWeight: FontWeight.w500)),
      subtitle: Text(
        'Error: ${test.error!.trim().split('\n').first.trim()}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Colors.redAccent, fontSize: 12),
      ),
      trailing: Text('${test.duration.toStringAsFixed(2)}s', style: const TextStyle(color: Colors.grey, fontSize: 13)),
      children: [
        Container(
          color: Colors.grey.shade100,
          padding: const EdgeInsets.all(16.0),
          alignment: Alignment.centerLeft,
          child: SelectableText(
            test.error!.trim(),
            style: const TextStyle(fontFamily: 'monospace', fontSize: 11, color: Colors.black87),
          ),
        )
      ],
    );
  }
}