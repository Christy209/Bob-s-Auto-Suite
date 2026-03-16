
import 'package:flutter/material.dart';
import 'package:desktopapp/reports/services/report_aggregator.dart';
import 'package:desktopapp/core/models/execution_summary.dart'; // Adjust import
import 'package:desktopapp/reports/widgets/summary_card.dart';
import 'package:desktopapp/reports/widgets/project_comparison_chart.dart';

class GlobalReportsScreen extends StatefulWidget {
  const GlobalReportsScreen({super.key});

  @override
  _GlobalReportsScreenState createState() => _GlobalReportsScreenState();
}

class _GlobalReportsScreenState extends State<GlobalReportsScreen> {
  final ReportAggregator _reportAggregator = ReportAggregator();
  late Future<List<ExecutionSummary>> _summariesFuture;

  @override
  void initState() {
    super.initState();
    _summariesFuture = _reportAggregator.loadLatestSummaryForAllProjects();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Global Reports'),
      ),
      body: FutureBuilder<List<ExecutionSummary>>(
        future: _summariesFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No reports found across any project.'));
          }

          final summaries = snapshot.data!;
          final globalSummary = _calculateGlobalTotals(summaries);

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                _buildGlobalSummary(globalSummary),
                const SizedBox(height: 20),
                Text('Projects Overview', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 10),
                Expanded(flex: 2, child: _buildProjectsTable(summaries)),
                const SizedBox(height: 20),
                Expanded(flex: 3, child: ProjectComparisonChart(summaries: summaries)),
              ],
            ),
          );
        },
      ),
    );
  }

  Map<String, int> _calculateGlobalTotals(List<ExecutionSummary> summaries) {
    int totalTests = 0;
    int passed = 0;
    int failed = 0;
    int skipped = 0;

    for (var summary in summaries) {
      totalTests += summary.totalTests;
      passed += summary.passed;
      failed += summary.failed;
      skipped += summary.skipped;
    }

    return {
      'total': totalTests,
      'passed': passed,
      'failed': failed,
      'skipped': skipped,
    };
  }

  Widget _buildGlobalSummary(Map<String, int> globalSummary) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        SummaryCard(title: 'Total Tests', value: globalSummary['total'].toString(), color: Colors.blue),
        SummaryCard(title: 'Passed', value: globalSummary['passed'].toString(), color: Colors.green),
        SummaryCard(title: 'Failed', value: globalSummary['failed'].toString(), color: Colors.red),
        SummaryCard(title: 'Skipped', value: globalSummary['skipped'].toString(), color: Colors.orange),
      ],
    );
  }

  Widget _buildProjectsTable(List<ExecutionSummary> summaries) {
    return Card(
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Project')),
          DataColumn(label: Text('Total')),
          DataColumn(label: Text('Passed')),
          DataColumn(label: Text('Failed')),
          DataColumn(label: Text('Skipped')),
        ],
        rows: summaries.map((summary) => DataRow(
          cells: [
            DataCell(Text(summary.projectName)),
            DataCell(Text(summary.totalTests.toString())),
            DataCell(Text(summary.passed.toString())),
            DataCell(Text(summary.failed.toString())),
            DataCell(Text(summary.skipped.toString())),
          ]
        )).toList(),
      ),
    );
  }
}
