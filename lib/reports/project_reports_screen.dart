
import 'package:flutter/material.dart';
import 'package:desktopapp/reports/services/report_aggregator.dart';
import 'package:desktopapp/core/models/execution_summary.dart'; // Adjust import to your model
import 'package:desktopapp/reports/widgets/summary_card.dart';
// Assuming you have a test case list widget
// import 'package:desktopapp/reports/widgets/test_case_list.dart'; 
// Assuming you have a chart widget
// import 'package:desktopapp/reports/widgets/project_execution_chart.dart'; 

class ProjectReportsScreen extends StatefulWidget {
  final String projectPath;

  const ProjectReportsScreen({super.key, required this.projectPath});

  @override
  _ProjectReportsScreenState createState() => _ProjectReportsScreenState();
}

class _ProjectReportsScreenState extends State<ProjectReportsScreen> {
  final ReportAggregator _reportAggregator = ReportAggregator();
  late Future<List<ExecutionSummary>> _executionsFuture;
  ExecutionSummary? _selectedExecution;

  @override
  void initState() {
    super.initState();
    _executionsFuture = _reportAggregator.loadExecutionsForProject(widget.projectPath);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Reports for ${widget.projectPath.split(r'').last}'),
      ),
      body: FutureBuilder<List<ExecutionSummary>>(
        future: _executionsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          } else if (snapshot.hasError) {
            return Center(child: Text('Error: ${snapshot.error}'));
          } else if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('No reports found for this project.'));
          }

          final executions = snapshot.data!;
          if (_selectedExecution == null && executions.isNotEmpty) {
            _selectedExecution = executions.first;
          }

          return Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildExecutionDropdown(executions),
                const SizedBox(height: 20),
                if (_selectedExecution != null)
                  _buildSummarySection(_selectedExecution!),
                // Placeholder for the list of test cases
                // Expanded(child: TestCaseList(summary: _selectedExecution!)),
                // Placeholder for the chart
                // SizedBox(height: 200, child: ProjectExecutionChart(summary: _selectedExecution!)),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildExecutionDropdown(List<ExecutionSummary> executions) {
    return DropdownButton<ExecutionSummary>(
      value: _selectedExecution,
      hint: const Text('Select an execution'),
      onChanged: (ExecutionSummary? newValue) {
        setState(() {
          _selectedExecution = newValue;
        });
      },
      items: executions.map<DropdownMenuItem<ExecutionSummary>>((summary) {
        return DropdownMenuItem<ExecutionSummary>(
          value: summary,
          child: Text('Execution from ${summary.executionDate.toIso8601String()}'),
        );
      }).toList(),
    );
  }

  Widget _buildSummarySection(ExecutionSummary summary) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        SummaryCard(title: 'Total Tests', value: summary.totalTests.toString(), color: Colors.blue),
        SummaryCard(title: 'Passed', value: summary.passed.toString(), color: Colors.green),
        SummaryCard(title: 'Failed', value: summary.failed.toString(), color: Colors.red),
        SummaryCard(title: 'Skipped', value: summary.skipped.toString(), color: Colors.orange),
      ],
    );
  }
}
