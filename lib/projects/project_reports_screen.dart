import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../services/workspace_service.dart';
// Import the existing reports_screen for reuse

class ProjectReportsScreen extends StatefulWidget {
  final String projectPath;

  const ProjectReportsScreen({super.key, required this.projectPath});

  @override
  State<ProjectReportsScreen> createState() => _ProjectReportsScreenState();
}

class _ProjectReportsScreenState extends State<ProjectReportsScreen> {
  @override
  Widget build(BuildContext context) {
    final projectName = p.basename(widget.projectPath);
    final projectExecutions = WorkspaceService.getExecutionsForProject(widget.projectPath);

    return Scaffold(
      appBar: AppBar(
        title: Text('Reports for $projectName'),
      ),
      body: projectExecutions.isEmpty
          ? const Center(
              child: Text('No execution history for this project yet.'),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // TODO: Implement Execution Summary (Total, Passed, Failed, Skipped)
                // TODO: Implement Bar Graph using fl_chart
                // TODO: Implement Full History of Logs
                Text('Execution History for $projectName'),
                // Placeholder for now, will integrate existing reports_screen components
                // For example, you can adapt _buildReportsList or _buildTestDetails from reports_screen.dart
                // to display project-specific logs.
              ],
            ),
    );
  }
}