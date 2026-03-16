import 'dart:io';
import 'package:flutter/material.dart';
import '../shared/widgets/sidebar.dart';
import '../projects/project_list_screen.dart';
import '../projects/project_model.dart';
import '../dashboard/dashboard_screen.dart';
import '../reports/reports_screen.dart';
import '../console/live_console_screen.dart';
import '../services/maven_runner.dart';
import '../execution/models/execution_result.dart';
import '../services/workspace_service.dart';
import '../core/utils/file_system_utils.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  String selected = "Dashboard";
  String? executingProjectName;
  ExecutionResult? lastExecutionResult;

  /// SINGLE SOURCE OF TRUTH
  final List<Project> projects = [];

  @override
  void initState() {
    super.initState();
    _loadWorkspaceProjects();

    // Set initial value from workspace (if available)
    lastExecutionResult = WorkspaceService.lastExecution.value;

    // Listen for global execution updates
    WorkspaceService.lastExecution.addListener(() {
      final res = WorkspaceService.lastExecution.value;
      if (res != null) {
        setState(() {
          lastExecutionResult = res;
        });
      }
    });
  }

  // Load workspace projects
  void _loadWorkspaceProjects() {
    projects.clear();
    final storedProjects = WorkspaceService.projects;
    for (final project in storedProjects) {
      if (project.path.isNotEmpty && Directory(project.path).existsSync()) {
        projects.add(project);
      }
    }
    setState(() {});
  }

  // Screen content
  Widget _screen() {
    switch (selected) {
      case "Dashboard":
        return DashboardScreen(
          onProjectsTap: () => setState(() => selected = "Projects"),
        );

      case "Projects":
        return ProjectListScreen(
          projects: projects,
          onCreate: (Project project) async {
            try {
              String projectPath = project.path.isNotEmpty
                  ? project.path
                  : await createProjectStructure(project.name);

              final newProject = Project(
                name: project.name,
                path: projectPath,
                type: project.type,
                createdAt: project.createdAt,
              );

              WorkspaceService.addProject(newProject);
              setState(() => projects.add(newProject));
            } catch (e) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Failed to create project: $e'),
                    backgroundColor: Colors.redAccent,
                  ),
                );
              }
            }
          },
          onRun: (projectName) {
            final project = projects.firstWhere(
              (p) => p.name == projectName,
              orElse: () => Project(
                name: projectName,
                path: '',
                type: ProjectType.maven,
                createdAt: DateTime.now(),
              ),
            );

            if (project.path.isEmpty) {
              setState(() => selected = 'Projects');
              return;
            }

            executingProjectName = project.name;

            // Open Live Console Screen with streaming logs
            final stream = MavenRunner.runMavenTestLive(project.path);
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => LiveConsoleScreen(
                  logStream: stream,
                  projectPath: project.path,
                  onExecutionComplete: (ExecutionResult result) {
                    _loadWorkspaceProjects();
                    setState(() {
                      lastExecutionResult = result;
                      selected = "Reports";
                    });
                  },
                ),
              ),
            ).then((_) {
              // Refresh projects when returning from LiveConsoleScreen via back button
              _loadWorkspaceProjects();
            });
          },
          onDelete: (project, deleteFromDisk) async {
            final confirmed = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Confirm Delete'),
                content: Text(
                  deleteFromDisk
                      ? 'Delete "${project.name}" from workspace and disk?'
                      : 'Remove "${project.name}" from workspace? (keeps files on disk)',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(ctx).pop(false),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.redAccent,
                    ),
                    onPressed: () => Navigator.of(ctx).pop(true),
                    child: const Text('Delete'),
                  ),
                ],
              ),
            );

            if (confirmed == true) {
              await WorkspaceService.deleteProject(
                project: project,
                deleteFromDisk: deleteFromDisk,
              );
              setState(() {
                projects.removeWhere((p) => p.path == project.path);
              });
            }
          },
        );

      case "Reports":
        String? reportProjectPath =
            lastExecutionResult?.projectPath ??
            (projects.isNotEmpty ? projects.first.path : null);

        if (reportProjectPath != null && reportProjectPath.isNotEmpty) {
          return ReportsScreen(projectPath: reportProjectPath);
        } else {
          return const Center(child: Text("No reports available."));
        }

      case "About":
        return const Center(child: Text("About"));

      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: Row(
        children: [
          AppSidebar(
            selected: selected,
            onSelect: (value) => setState(() => selected = value),
          ),
          Expanded(
            child: Padding(padding: const EdgeInsets.all(20), child: _screen()),
          ),
        ],
      ),
    );
  }
}
