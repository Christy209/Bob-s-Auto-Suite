import 'dart:io';
import 'package:flutter/material.dart';
import '../services/workspace_service.dart';
import '../core/utils/file_system_utils.dart';
import 'package:intl/intl.dart';
import 'widgets/dashboard_stat_card.dart';
import '../execution/models/execution_result.dart';
import '../reports/execution_report_screen.dart';
import 'test_cases_page.dart';
import '../execution/run_options_dialog.dart';

class DashboardScreen extends StatefulWidget {
  final VoidCallback onProjectsTap;

  const DashboardScreen({super.key, required this.onProjectsTap});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int projectCount = 0;
  int totalTestCases = 0;
  String lastRunText = 'No executions yet';
  ExecutionResult? _lastExecution;

  @override
  void initState() {
    super.initState();
    _loadStats();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadStats();
  }

  Future<void> _loadStats() async {
    try {
      final projects = await WorkspaceService.loadProjects();
      projectCount = projects.length;
      totalTestCases = 0;
      for (final project in projects) {
        if (Directory(project.path).existsSync()) {
          final testCases = await scanForTestCases(project.path);
          totalTestCases += testCases.length;
        }
      }
      final lastExec = WorkspaceService.lastExecution.value;
      _lastExecution = lastExec;
      lastRunText = lastExec != null 
        ? DateFormat('hh:mm a').format(DateTime.parse(lastExec.timestamp!)) 
        : 'No executions yet';
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint("Error loading dashboard stats: $e");
    }
  }

  Future<void> _handleRunAll() async {
    // Ensure we have projects loaded
    var projects = WorkspaceService.projects;
    if (projects.isEmpty) {
      await WorkspaceService.loadProjects();
      projects = WorkspaceService.projects;
    }

    if (projects.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No projects found to run.')),
        );
      }
      return;
    }

    // Use the first project for context
    final projectPath = projects.first.path;

    if (mounted) {
      final result = await showDialog(
        context: context,
        builder: (context) => RunOptionsDialog(
          runType: 'Run All',
          projectPath: projectPath,
        ),
      );

      if (result != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Starting execution...'),
            backgroundColor: Colors.blue,
          ),
        );
        // Trigger execution logic here via ExecutionService if available
      }
    }
  }

  Widget _buildLastRunChart(ExecutionResult result) {
    Widget buildStatRow(String label, int count, Color color) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 2.0),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
            const Spacer(),
            Text(
              count.toString(),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }

    final total = result.passed + result.failed + result.skipped;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        buildStatRow("Passed", result.passed, Colors.green),
        buildStatRow("Failed", result.failed, Colors.red),
        buildStatRow("Skipped", result.skipped, Colors.orange),
        if (total > 0) ...[
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Row(
              children: [
                if (result.passed > 0)
                  Flexible(flex: result.passed, child: Container(height: 8, color: Colors.green)),
                if (result.failed > 0)
                  Flexible(flex: result.failed, child: Container(height: 8, color: Colors.red)),
                if (result.skipped > 0)
                  Flexible(flex: result.skipped, child: Container(height: 8, color: Colors.orange)),
              ],
            ),
          ),
        ]
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SingleChildScrollView( // Kept for responsiveness on smaller screens
        padding: const EdgeInsets.all(28.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Dashboard Title
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "Dashboard",
                  style: TextStyle(
                    fontSize: 36,
                    fontWeight: FontWeight.w700,
                    color: Colors.black,
                    letterSpacing: -0.5,
                  ),
                ),
                Row(
                  children: [
                    ElevatedButton.icon(
                      onPressed: _handleRunAll,
                      icon: const Icon(Icons.play_arrow, size: 18),
                      label: const Text("Run All Tests"),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2563EB),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      ),
                    ),
                    const SizedBox(width: 16),
                    IconButton(
                      icon: const Icon(Icons.refresh),
                      onPressed: _loadStats,
                      tooltip: 'Refresh Stats',
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 32),

            // Dashboard Cards
            Row(
              children: [
                Expanded(
                  child: DashboardStatCard(
                    title: "Projects",
                    value: projectCount.toString(),
                    imagePath: null,
                    iconData: Icons.folder,
                    startColor: const Color(0xFF0A1D37),
                    endColor: const Color(0xFF1C3F60),
                    onTap: widget.onProjectsTap,
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: DashboardStatCard(
                    title: "Test Cases",
                    value: totalTestCases.toString(),
                    imagePath: null,
                    iconData: Icons.check_circle_outline,
                    startColor: const Color(0xFF2563EB),
                    endColor: const Color(0xFF3B82F6),
                    underline: true,
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (context) => const TestCasesPage()),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 24),
                Expanded(
                  child: DashboardStatCard(
                    title: "Last Run",
                    value: lastRunText,
                    imagePath: null,
                    iconData: Icons.play_arrow,
                    startColor: const Color(0xFF059669),
                    endColor: const Color(0xFF10B981),
                    valueWidget: _lastExecution != null && _lastExecution!.totalTests > 0
                        ? _buildLastRunChart(_lastExecution!)
                        : null,
                    onTap: () {
                      final lastExec = WorkspaceService.lastExecution.value;
                      if (lastExec != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => ExecutionReportScreen(execution: lastExec),
                          ),
                        );
                      } else {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('No execution report available to display.'),
                            backgroundColor: Colors.orange,
                          ),
                        );
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
