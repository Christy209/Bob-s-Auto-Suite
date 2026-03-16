import 'package:flutter/material.dart';
import '../services/workspace_service.dart';
import '../execution/models/execution_result.dart';
import '../execution/live_execution_screen.dart';

class ProjectTestResults extends StatefulWidget {
  final String projectPath;
  final Function(String testName, String error)? onOpenStackTrace;

  const ProjectTestResults({
    super.key,
    required this.projectPath,
    this.onOpenStackTrace,
  });

  @override
  State<ProjectTestResults> createState() => _ProjectTestResultsState();
}

class _ProjectTestResultsState extends State<ProjectTestResults> {
  String _selectedFilter = "total";
  bool _isExpanded = false;
  late final ValueNotifier<ExecutionResult?> _executionNotifier;

  @override
  void initState() {
    super.initState();
    _executionNotifier = WorkspaceService.getNotifier(widget.projectPath);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ExecutionResult?>(
      valueListenable: _executionNotifier,
      builder: (context, execution, child) {
        final hasExecution = execution != null;
        final filteredTests = hasExecution
            ? _getFilteredTests(execution)
            : <TestResult>[];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER
            GestureDetector(
              onTap: () {
                if (hasExecution) {
                  setState(() {
                    _isExpanded = !_isExpanded;
                  });
                }
              },
              child: Padding(
                padding: const EdgeInsets.only(left: 16, top: 4, bottom: 4),
                child: Row(
                  children: [
                    Icon(
                      _isExpanded && hasExecution
                          ? Icons.keyboard_arrow_down
                          : Icons.keyboard_arrow_right,
                      size: 16,
                      color: Colors.white70,
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.assessment,
                      size: 14,
                      color: hasExecution
                          ? _getStatusColor(execution)
                          : Colors.grey,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      "Test Results",
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.terminal, size: 16),
                      tooltip: "View Console Log",
                      color: hasExecution ? Colors.white70 : Colors.white24,
                      splashRadius: 18,
                      onPressed: hasExecution
                          ? () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => LiveExecutionScreen(
                                    projectPath: widget.projectPath,
                                    isHistoricalView: true,
                                  ),
                                ),
                              );
                            }
                          : null,
                    ),
                    if (hasExecution) ...[
                      _buildBadge("T", execution.totalTests, Colors.blue),
                      const SizedBox(width: 4),
                      _buildBadge("P", execution.passed, Colors.green),
                      const SizedBox(width: 4),
                      _buildBadge("F", execution.failed, Colors.red),
                      const SizedBox(width: 4),
                      _buildBadge("S", execution.skipped, Colors.orange),
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(right: 8.0),
                        child: Text(
                          "No results yet",
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontSize: 11,
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            if (_isExpanded && hasExecution)
              Padding(
                padding: const EdgeInsets.only(left: 24, right: 8, bottom: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildSummaryCard(execution),
                    const SizedBox(height: 8),

                    if (filteredTests.isNotEmpty)
                      ...filteredTests.map((test) => _buildTestItem(test))
                    else
                      Text(
                        "No ${_selectedFilter.toUpperCase()} tests",
                        style: TextStyle(color: Colors.grey[600], fontSize: 10),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }

  // FILTER LOGIC
  List<TestResult> _getFilteredTests(ExecutionResult execution) {
    if (_selectedFilter == "total") {
      return execution.testResults;
    }

    return execution.testResults
        .where((t) => t.status.toLowerCase() == _selectedFilter)
        .toList();
  }

  // STATUS COLOR
  Color _getStatusColor(ExecutionResult result) {
    if (result.failed > 0) return Colors.red;
    if (result.passed == result.totalTests && result.totalTests > 0) {
      return Colors.green;
    }
    if (result.skipped > 0) return Colors.orange;
    return Colors.grey;
  }

  // SMALL BADGE
  Widget _buildBadge(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        "$label:$count",
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  // SUMMARY CARD (CLICKABLE FILTER)
  Widget _buildSummaryCard(ExecutionResult execution) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildSummaryItem("Total", execution.totalTests, Colors.blue),
          _buildSummaryItem("Passed", execution.passed, Colors.green),
          _buildSummaryItem("Failed", execution.failed, Colors.red),
          _buildSummaryItem("Skipped", execution.skipped, Colors.orange),
        ],
      ),
    );
  }

  Widget _buildSummaryItem(String label, int value, Color color) {
    final filterKey = label.toLowerCase();
    final isSelected = _selectedFilter == filterKey;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedFilter = filterKey;
          _isExpanded = true;
        });
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.25) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          children: [
            Text(
              value.toString(),
              style: TextStyle(
                color: color,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.6),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // TEST ROW
  Widget _buildTestItem(TestResult test) {
    Color statusColor;
    IconData statusIcon;

    switch (test.status) {
      case 'passed':
        statusColor = Colors.green;
        statusIcon = Icons.check_circle;
        break;
      case 'failed':
        statusColor = Colors.red;
        statusIcon = Icons.cancel;
        break;
      case 'skipped':
        statusColor = Colors.orange;
        statusIcon = Icons.skip_next;
        break;
      default:
        statusColor = Colors.grey;
        statusIcon = Icons.help_outline;
    }

    return GestureDetector(
      onTap: test.error != null
          ? () {
              widget.onOpenStackTrace?.call(test.name, test.error!);
            }
          : null,
      child: Container(
        margin: const EdgeInsets.only(bottom: 3),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.02),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Row(
          children: [
            Icon(statusIcon, size: 12, color: statusColor),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                test.name,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 11,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            Text(
              "${test.duration.toStringAsFixed(2)}s",
              style: TextStyle(
                color: Colors.white.withOpacity(0.4),
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
