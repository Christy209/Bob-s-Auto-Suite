import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../execution/models/execution_result.dart';

class ReportComparisonScreen extends StatelessWidget {
  final ExecutionResult result1;
  final ExecutionResult result2;

  const ReportComparisonScreen({
    super.key,
    required this.result1,
    required this.result2,
  });

  @override
  Widget build(BuildContext context) {
    // Sort results by timestamp, older first
    final older =
        DateTime.parse(
          result1.timestamp,
        ).isBefore(DateTime.parse(result2.timestamp))
        ? result1
        : result2;
    final newer = older == result1 ? result2 : result1;

    final Set<String> olderTestNames = older.testResults
        .map((t) => t.name)
        .toSet();
    final Set<String> newerTestNames = newer.testResults
        .map((t) => t.name)
        .toSet();

    final newTests = newer.testResults
        .where((t) => !olderTestNames.contains(t.name))
        .toList();
    final removedTests = older.testResults
        .where((t) => !newerTestNames.contains(t.name))
        .toList();
    final commonTests = newer.testResults
        .where((t) => olderTestNames.contains(t.name))
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text('Compare: ${p.basename(older.projectPath)}')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Summary Comparison",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildSummaryColumn(context, "Older Run", older),
                ),
                const VerticalDivider(width: 32),
                Expanded(
                  child: _buildSummaryColumn(context, "Newer Run", newer),
                ),
              ],
            ),
            const Divider(height: 40, thickness: 1),

            // Test status changes
            const Text(
              "Test Status Changes",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            ..._buildStatusChangeList(older, newer, commonTests),

            const Divider(height: 40, thickness: 1),

            // New tests
            const Text(
              "New Tests",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            if (newTests.isEmpty) const Text("No new tests found."),
            ...newTests.map((test) => _buildTestTile(test, isNew: true)),

            const Divider(height: 40, thickness: 1),

            // Removed tests
            const Text(
              "Removed Tests",
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            if (removedTests.isEmpty) const Text("No removed tests found."),
            ...removedTests.map(
              (test) => _buildTestTile(test, isRemoved: true),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryColumn(
    BuildContext context,
    String title,
    ExecutionResult result,
  ) {
    String dateStr = result.timestamp;
    try {
      final date = DateTime.parse(result.timestamp);
      dateStr =
          "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}";
    } catch (_) {}

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        Text(dateStr, style: const TextStyle(color: Colors.grey)),
        const SizedBox(height: 12),
        _summaryRow("Total", result.totalTests.toString(), Colors.blue),
        _summaryRow("Passed", result.passed.toString(), Colors.green),
        _summaryRow("Failed", result.failed.toString(), Colors.red),
        _summaryRow("Skipped", result.skipped.toString(), Colors.orange),
      ],
    );
  }

  Widget _summaryRow(String label, String value, Color color) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontSize: 14)),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildStatusChangeList(
    ExecutionResult older,
    ExecutionResult newer,
    List<TestResult> commonTests,
  ) {
    final List<Widget> changedWidgets = [];
    final olderTestMap = {for (var t in older.testResults) t.name: t};

    for (final newTest in commonTests) {
      final oldTest = olderTestMap[newTest.name];
      if (oldTest != null && oldTest.status != newTest.status) {
        changedWidgets.add(
          Card(
            margin: const EdgeInsets.symmetric(vertical: 4),
            child: ListTile(
              leading: const Icon(Icons.change_history),
              title: Text(newTest.name),
              subtitle: Row(
                children: [
                  _statusChip(oldTest.status),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8.0),
                    child: Icon(
                      Icons.arrow_forward,
                      size: 16,
                      color: Colors.grey,
                    ),
                  ),
                  _statusChip(newTest.status),
                ],
              ),
            ),
          ),
        );
      }
    }
    if (changedWidgets.isEmpty) {
      return [const Text("No status changes in common tests.")];
    }
    return changedWidgets;
  }

  Widget _statusChip(String status) {
    Color color;
    IconData icon;
    switch (status.toLowerCase()) {
      case 'passed':
        color = Colors.green;
        icon = Icons.check;
        break;
      case 'failed':
        color = Colors.red;
        icon = Icons.close;
        break;
      default:
        color = Colors.orange;
        icon = Icons.skip_next;
    }
    return Chip(
      avatar: Icon(icon, color: color, size: 16),
      label: Text(status.toUpperCase()),
      backgroundColor: color.withOpacity(0.15),
      labelStyle: TextStyle(
        color: color,
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }

  Widget _buildTestTile(
    TestResult test, {
    bool isNew = false,
    bool isRemoved = false,
  }) {
    IconData icon;
    Color color;
    String subtitle;
    if (isNew) {
      icon = Icons.add_circle_outline;
      color = Colors.green;
      subtitle = 'Added in the newer run';
    } else {
      icon = Icons.remove_circle_outline;
      color = Colors.red;
      subtitle = 'Removed in the newer run';
    }

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(test.name),
        subtitle: Text(subtitle),
        trailing: Text("${test.duration.toStringAsFixed(2)}s"),
      ),
    );
  }
}
