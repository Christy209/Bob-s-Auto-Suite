
import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:desktopapp/core/models/execution_summary.dart'; // Assuming this is your model
import 'package:desktopapp/core/services/project_service.dart'; // Assuming this service exists

class ReportAggregator {
  final ProjectService _projectService = ProjectService(); // Assuming singleton or DI

  /// Loads all execution summary files for a single project.
  Future<List<ExecutionSummary>> loadExecutionsForProject(String projectPath) async {
    final reportsDir = Directory(p.join(projectPath, 'reports'));
    if (!await reportsDir.exists()) {
      return [];
    }

    final List<ExecutionSummary> summaries = [];
    await for (final entity in reportsDir.list()) {
      if (entity is File && entity.path.endsWith('.json')) {
        try {
          final content = await entity.readAsString();
          final data = jsonDecode(content);
          summaries.add(ExecutionSummary.fromJson(data)); // Assuming a fromJson factory
        } catch (e) {
          print('Error parsing report file: ${entity.path}, Error: $e');
        }
      }
    }
    // Sort by date, newest first
    summaries.sort((a, b) => b.executionDate.compareTo(a.executionDate));
    return summaries;
  }

  /// Aggregates the latest execution summary from ALL projects.
  Future<List<ExecutionSummary>> loadLatestSummaryForAllProjects() async {
    final allProjects = await _projectService.getProjects(); // You need a method to get all projects
    final List<ExecutionSummary> latestSummaries = [];

    for (final project in allProjects) {
      final projectSummaries = await loadExecutionsForProject(project.path);
      if (projectSummaries.isNotEmpty) {
        latestSummaries.add(projectSummaries.first); // Add the most recent one
      }
    }
    return latestSummaries;
  }
}

// Mock/Placeholder for ExecutionSummary if you need to adapt
// You should replace this with your actual model.
/*
class ExecutionSummary {
  final String projectName;
  final DateTime executionDate;
  final int totalTests;
  final int passed;
  final int failed;
  final int skipped;

  ExecutionSummary({
    required this.projectName,
    required this.executionDate,
    required this.totalTests,
    required this.passed,
    required this.failed,
    required this.skipped,
  });

  factory ExecutionSummary.fromJson(Map<String, dynamic> json) {
    return ExecutionSummary(
      projectName: json['projectName'] ?? 'Unknown Project',
      executionDate: DateTime.parse(json['executionDate']),
      totalTests: json['totalTests'] ?? 0,
      passed: json['passed'] ?? 0,
      failed: json['failed'] ?? 0,
      skipped: json['skipped'] ?? 0,
    );
  }
}
*/

// Mock/Placeholder for ProjectService
// You should replace this with your actual service.
/*
class Project {
  final String name;
  final String path;

  Project({required this.name, required this.path});
}

class ProjectService {
  Future<List<Project>> getProjects() async {
    // This should be implemented to return a list of all projects.
    // For demonstration, it returns a hardcoded list.
    return [
      Project(name: 'ProjectA', path: 'C:/path/to/ProjectA'),
      Project(name: 'ProjectB', path: 'C:/path/to/ProjectB'),
    ];
  }
}
*/
