import 'dart:io';
import 'package:flutter/material.dart';

import '../shared/widgets/sidebar.dart';
import '../projects/project_list_screen.dart';
import '../projects/project_model.dart';
import '../dashboard/dashboard_screen.dart';
import '../console/live_console_screen.dart';
import '../services/maven_runner.dart';
import '../execution/models/execution_result.dart';
import '../services/workspace_service.dart';
import '../core/utils/file_system_utils.dart';
import '../reports/reports_screen.dart';
import '../reports/login_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  String selected = "Dashboard";
  ExecutionResult? lastExecutionResult;

  final List<Project> projects = [];

  @override
  void initState() {
    super.initState();
    _loadWorkspaceProjects();

    lastExecutionResult = WorkspaceService.lastExecution.value;

    WorkspaceService.lastExecution.addListener(() {
      final res = WorkspaceService.lastExecution.value;
      if (res != null && mounted) {
        setState(() {
          lastExecutionResult = res;
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Welcome!')));
      }
    });
  }

  void _loadWorkspaceProjects() {
    projects.clear();

    final storedProjects = WorkspaceService.projects;

    for (final project in storedProjects) {
      if (project.path.isNotEmpty && Directory(project.path).existsSync()) {
        projects.add(project);
      }
    }

    if (mounted) {
      setState(() {});
    }
  }

  /// ✅ SIMPLE NAVIGATION (NO RESTORE LOGIC)
  Future<T?> navigateToFullScreen<T>(
    Widget screen,
    String currentScreen,
  ) async {
    return await Navigator.push<T>(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  Widget _screen() {
    switch (selected) {
      case "Dashboard":
        return DashboardScreen(
          onProjectsTap: () {
            setState(() {
              selected = "Projects";
            });
          },
        );

      case "Projects":
        return ProjectListScreen(
          projects: projects,
          onNavigateToFullScreen: navigateToFullScreen,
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

              setState(() {
                projects.add(newProject);
              });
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
              // This is triggered from ProjectListScreen after an execution is complete.
              // The user expects to see the Dashboard, so we'll navigate there.
              if (mounted) {
                setState(() => selected = 'Dashboard');
              }
              return;
            }

            final stream = MavenRunner.runMavenTestLive(project.path);

            navigateToFullScreen(
              LiveConsoleScreen(
                logStream: stream,
                projectPath: project.path,
                onExecutionComplete: (ExecutionResult result) {
                  if (mounted) {
                    setState(() {
                      lastExecutionResult = result;
                    });
                  }
                },
              ),
              selected,
            ).then((_) {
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
                      : 'Remove "${project.name}" from workspace?',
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
        return const Center(child: Text("Screen not found"));
    }
  }

  void _logout() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: Row(
        children: [
          AppSidebar(
            selected: selected,
            onSelect: (value) {
              setState(() => selected = value);
            },
            onLogout: _logout,
          ),
          Expanded(
            child: Padding(padding: const EdgeInsets.all(20), child: _screen()),
          ),
        ],
      ),
    );
  }
}
