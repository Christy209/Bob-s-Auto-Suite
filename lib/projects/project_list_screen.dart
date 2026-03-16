import 'dart:io';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:xml/xml.dart';
import 'project_model.dart';
import 'folder_tree.dart';
import 'create_project_dialog.dart';
import '../core/utils/file_system_utils.dart';
import '../services/maven_runner.dart';
import '../execution/run_options_dialog.dart';
import '../execution/live_execution_screen.dart';
import '../execution/models/execution_result.dart';

class ProjectListScreen extends StatefulWidget {
  const ProjectListScreen({
    super.key,
    required this.projects,
    required this.onCreate,
    this.onRun,
    this.onDelete,
    this.onNavigateToFullScreen, // Callback for proper navigation tracking
  });

  final List<Project> projects;
  final Function(Project) onCreate;
  final Function(String)? onRun;
  final Function(Project, bool)? onDelete;
  final Function(Widget, String)? onNavigateToFullScreen;

  @override
  State<ProjectListScreen> createState() => _ProjectListScreenState();
}

class _ProjectListScreenState extends State<ProjectListScreen> {
  bool _openingRunAs = false;
  bool _openingDebugAs = false;

  @override
  void initState() {
    super.initState();
    MavenRunner.currentExecution.addListener(_onExecutionStateChanged);
  }

  @override
  void dispose() {
    MavenRunner.currentExecution.removeListener(_onExecutionStateChanged);
    super.dispose();
  }

  void _onExecutionStateChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final runningExecution = MavenRunner.currentExecution.value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Projects'),
        actions: [
          if (runningExecution != null)
            TextButton.icon(
              onPressed: () {
                _navigateToConsole(
                  context,
                  runningExecution.projectPath,
                  runningExecution.logStream,
                );
              },
              icon: const Icon(Icons.play_circle_outline, color: Colors.green),
              label: const Text(
                'View Live Execution',
                style: TextStyle(color: Colors.white),
              ),
            ),
          Tooltip(
            message: 'Import an existing project',
            child: ElevatedButton.icon(
              onPressed: () => _importProject(context),
              icon: const Icon(Icons.file_upload),
              label: const Text('Import Project'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Tooltip(
            message: 'Create a new project',
            child: ElevatedButton.icon(
              onPressed: () => _showCreateProjectDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('Create Project'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
              ),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: widget.projects.isEmpty
                ? const Center(
                    child: Text(
                      "No projects created yet",
                      style: TextStyle(color: Colors.grey),
                    ),
                  )
                : ListView.builder(
                    itemCount: widget.projects.length,
                    itemBuilder: (context, index) {
                      final project = widget.projects[index];
                      return GestureDetector(
                        onSecondaryTapDown: (details) {
                          _showProjectContextMenu(
                            context,
                            details.globalPosition,
                            project,
                          );
                        },
                        child: Card(
                          elevation: 2,
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            leading: SizedBox(
                              width: 72,
                              height: 48,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: Container(
                                      width: 48,
                                      height: 48,
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE9F0FA),
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: const Center(
                                        child: Icon(
                                          Icons.folder,
                                          size: 24,
                                          color: Color(0xFF0A1D37),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            title: Text(project.name),
                            subtitle: Text(project.path),
                            trailing: TextButton(
                              onPressed: () =>
                                  _showDeleteDialog(context, project),
                              child: const Text(
                                'Delete',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
                            onTap: () async {
                              final dir = Directory(project.path);
                              if (!await dir.exists()) {
                                // ignore: use_build_context_synchronously
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Project directory not found.',
                                    ),
                                  ),
                                );
                                return;
                              }
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => Scaffold(
                                    appBar: AppBar(title: Text(project.name)),
                                    body: FolderTree(
                                      directory: dir,
                                      onNavigateToFullScreen:
                                          widget.onNavigateToFullScreen,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // ================= IMPORT PROJECT FROM PATH (Drag and Drop) =================
  Future<void> _importProjectFromPath(String path) async {
    final normalizedPath = p.normalize(path);
    final folderName = p.basename(normalizedPath);

    widget.onCreate(
      Project(
        name: folderName,
        type: ProjectType.maven,
        createdAt: DateTime.now(),
        path: normalizedPath,
      ),
    );

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Project "$folderName" imported successfully!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  // ================= IMPORT PROJECT =================
  Future<void> _importProject(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (context) => _ImportWizardDialog(
        onImportMaven: () => _importMavenProject(context),
        onCreate: widget.onCreate,
      ),
    );
  }

  Future<void> _importMavenProject(BuildContext context) async {
    final result = await FilePicker.platform.getDirectoryPath();

    if (result != null) {
      final normalizedPath = p.normalize(result); // ✅ FIX
      final folderName = p.basename(normalizedPath); // ✅ FIX

      widget.onCreate(
        Project(
          name: folderName,
          type: ProjectType.maven,
          createdAt: DateTime.now(),
          path: normalizedPath,
        ),
      );
    }
  }

  // ================= DELETE PROJECT =================
  void _showDeleteDialog(BuildContext context, Project project) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Project'),
        content: Text(
          'Do you want to remove "${project.name}" from workspace or delete from disk as well?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.onDelete?.call(project, false);
            },
            child: const Text('Remove only'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () {
              Navigator.of(ctx).pop();
              widget.onDelete?.call(project, true);
            },
            child: const Text('Delete from disk'),
          ),
        ],
      ),
    );
  }

  // ================= CREATE PROJECT =================
  void _showCreateProjectDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) {
        return CreateProjectDialog(onCreate: widget.onCreate);
      },
    );
  }

  // ================= CONTEXT MENU =================
  void _showProjectContextMenu(
    BuildContext context,
    Offset position,
    Project project,
  ) {
    showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx + 1,
        position.dy + 1,
      ),
      color: Colors.white,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(color: Colors.grey.shade400, width: 0.5),
      ),
      items: [
        // Execution Mode
        PopupMenuItem<String>(
          value: 'execution_mode',
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: const SizedBox(
            width: 200,
            child: Text(
              'Execution Mode',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black87,
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
          onTap: () {
            _showExecutionModeDialog(context, project);
          },
        ),
        // Divider
        const PopupMenuDivider(height: 1),
        // Refresh
        PopupMenuItem<String>(
          value: 'refresh',
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: const SizedBox(
            width: 200,
            child: Text(
              'Refresh',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black87,
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
          onTap: () {
            _refreshProject(context, project);
          },
        ),
      ],
    );
  }

  Future<void> _showExecutionModeDialog(
    BuildContext context,
    Project project,
  ) async {
    // Show RunOptionsDialog with all 4 execution modes to choose from
    debugPrint(
      'DEBUG: Opening RunOptionsDialog with all execution modes for ${project.name}',
    );

    final options = await showDialog<RunOptions>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => RunOptionsDialog(
        runType: 'Execution Mode',
        projectPath: project.path,
      ),
    );

    debugPrint('DEBUG: RunOptionsDialog returned: $options');
    if (!mounted || options == null) return;

    // Run tests with selected options
    await _runTestsWithOptions(project, options);
  }

  Future<void> _openTestCaseSubmenu(
    BuildContext context,
    Offset position,
    Project project,
    List<String> testCases,
  ) async {
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx + 400,
        position.dy + 60,
        position.dx + 401,
        position.dy + 61,
      ),
      color: Colors.white,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(color: Colors.grey.shade400, width: 0.5),
      ),
      items: testCases.map((testCase) {
        return PopupMenuItem<String>(
          value: testCase,
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: SizedBox(
            width: 200,
            child: Text(
              testCase,
              style: const TextStyle(fontSize: 13, color: Colors.black87),
            ),
          ),
        );
      }).toList(),
    );

    if (action != null && mounted) {
      Navigator.of(context).pop();
      _runSelectedTestCase(project, action);
    }
  }

  Future<List<String>> _loadTestCasesFromProject(String projectPath) async {
    try {
      final testNgPath = p.join(projectPath, 'testng.xml');
      final file = File(testNgPath);

      if (!await file.exists()) {
        return [];
      }

      final document = XmlDocument.parse(await file.readAsString());
      final tests = document
          .findAllElements('test')
          .map((node) => node.getAttribute('name'))
          .where((name) => name != null)
          .cast<String>()
          .toList();

      return tests;
    } catch (e) {
      debugPrint('Error loading test cases: $e');
      return [];
    }
  }

  Future<void> _runHeadlessExecution(Project project) async {
    final stream = MavenRunner.runMavenTestLive(project.path, headless: true);
    _navigateToConsole(context, project.path, stream);
  }

  Future<void> _runTestsWithOptions(Project project, RunOptions options) async {
    // If specific test cases are selected, run those tests
    if (options.selectedTestCases != null &&
        options.selectedTestCases!.isNotEmpty) {
      debugPrint(
        'DEBUG: Running ${options.selectedTestCases!.length} test case(s): ${options.selectedTestCases}',
      );

      // Run all selected test cases sequentially in a single Maven process.
      // MavenRunner will join them with commas for the -Dtest argument.
      final stream = MavenRunner.runMavenTestLive(
        project.path,
        testCases: options.selectedTestCases,
        headless: options.isHeadless,
        parallel: false, // Explicitly run sequentially for selected test cases.
        browser: options.browser,
      );
      _navigateToConsole(context, project.path, stream);
      return;
    }

    // Otherwise run all tests with the selected options
    final stream = MavenRunner.runMavenTestLive(
      project.path,
      headless: options.isHeadless,
      parallel: options.isParallel,
      threadCount: options.parallelThreads,
      browser: options.browser,
    );
    _navigateToConsole(context, project.path, stream);
  }

  Future<void> _runHeadlessExecutionWithOptions(Project project) async {
    final options = await showDialog<RunOptions>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) =>
          RunOptionsDialog(runType: 'Headless Run', projectPath: project.path),
    );
    if (!mounted || options == null) return;

    final stream = MavenRunner.runMavenTestLive(
      project.path,
      headless: options.isHeadless,
      parallel: options.isParallel,
      threadCount: options.parallelThreads,
      browser: options.browser,
    );
    _navigateToConsole(context, project.path, stream);
  }

  Future<void> _runParallelExecutionWithOptions(Project project) async {
    final options = await showDialog<RunOptions>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) =>
          RunOptionsDialog(runType: 'Parallel Run', projectPath: project.path),
    );
    debugPrint('DEBUG: _runParallelExecutionWithOptions - options=$options');
    debugPrint(
      'DEBUG: options.isParallel=${options?.isParallel}, options.browser=${options?.browser}, options.parallelThreads=${options?.parallelThreads}',
    );
    if (!mounted || options == null) return;

    final stream = MavenRunner.runMavenTestLive(
      project.path,
      headless: options.isHeadless,
      parallel: options.isParallel,
      threadCount: options.parallelThreads,
      browser: options.browser,
    );
    debugPrint(
      'DEBUG: Started MavenRunner with parallel=${options.isParallel}',
    );
    _navigateToConsole(context, project.path, stream);
  }

  void _runParallelExecution(Project project) {
    final stream = MavenRunner.runMavenTestLive(
      project.path,
      parallel: true,
      threadCount: 4,
    );
    _navigateToConsole(context, project.path, stream);
  }

  void _runTestNGExecution(Project project) {
    _findTestNgXmlFile(project);
  }

  Future<void> _findTestNgXmlFile(Project project) async {
    try {
      final projectDir = Directory(project.path);
      final testNgFiles = projectDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => p.basename(f.path).toLowerCase() == 'testng.xml')
          .toList();

      if (testNgFiles.isNotEmpty) {
        final stream = MavenRunner.runTestNgXmlLive(
          project.path,
          testNgFiles.first.path,
        );
        _navigateToConsole(context, project.path, stream);
      } else {
        final stream = MavenRunner.runMavenTestLive(project.path);
        _navigateToConsole(context, project.path, stream);
      }
    } catch (e) {
      debugPrint('Error running TestNG: $e');
    }
  }

  void _runSelectedTestCase(Project project, String testCaseName) {
    _findTestNgXmlAndRun(project, testCaseName);
  }

  Future<void> _findTestNgXmlAndRun(
    Project project,
    String testCaseName,
  ) async {
    try {
      final projectDir = Directory(project.path);
      final testNgFiles = projectDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => p.basename(f.path).toLowerCase() == 'testng.xml')
          .toList();

      if (testNgFiles.isNotEmpty) {
        final stream = MavenRunner.runTestNgXmlLive(
          project.path,
          testNgFiles.first.path,
        );
        _navigateToConsole(context, project.path, stream);
      } else {
        final stream = MavenRunner.runMavenTestLive(project.path);
        _navigateToConsole(context, project.path, stream);
      }
    } catch (e) {
      debugPrint('Error running selected test case: $e');
    }
  }

  Future<void> _openRunAsSubmenu(
    BuildContext context,
    Offset position,
    Project project,
  ) async {
    if (_openingRunAs) return;
    _openingRunAs = true;
    try {
      final res = await _showRunAsSubmenu(context, position, project);
      // If a submenu item was selected, close the main menu too
      if (res != null && mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      _openingRunAs = false;
    }
  }

  Future<void> _openDebugAsSubmenu(
    BuildContext context,
    Offset position,
    Project project,
  ) async {
    if (_openingDebugAs) return;
    _openingDebugAs = true;
    try {
      final res = await _showDebugAsSubmenu(context, position, project);
      if (res != null && mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      _openingDebugAs = false;
    }
  }

  // ================= RUN AS SUBMENU =================
  Future<String?> _showRunAsSubmenu(
    BuildContext context,
    Offset position,
    Project project,
  ) {
    // local state for checkboxes
    bool headless = false;
    bool parallel = false;
    int threads = 4;

    return showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx + 200, // Offset to the right
        position.dy,
        position.dx + 201,
        position.dy + 1,
      ),
      color: Colors.white,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(color: Colors.grey.shade400, width: 0.5),
      ),
      items: [
        // options row with checkboxes
        PopupMenuItem<String>(
          enabled: false,
          padding: EdgeInsets.zero,
          child: StatefulBuilder(
            builder: (ctx, setState) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CheckboxListTile(
                    title: const Text('Headless'),
                    value: headless,
                    onChanged: (v) => setState(() => headless = v ?? false),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  CheckboxListTile(
                    title: const Text('Parallel'),
                    value: parallel,
                    onChanged: (v) => setState(() => parallel = v ?? false),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  if (parallel)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          const Text('Threads:'),
                          Expanded(
                            child: Slider(
                              value: threads.toDouble(),
                              min: 1,
                              max: 16,
                              divisions: 15,
                              label: '$threads',
                              onChanged: (d) =>
                                  setState(() => threads = d.toInt()),
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Divider(height: 1),
                ],
              );
            },
          ),
        ),
        PopupMenuItem<String>(
          value: 'testng_test',
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: const SizedBox(
            width: 180,
            child: Text(
              'TestNG Test',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black87,
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
          onTap: () {
            debugPrint('Opening RunOptionsDialog for TestNG Test');
            showDialog<RunOptions>(
              context: context,
              barrierDismissible: false,
              builder: (ctx) => RunOptionsDialog(
                runType: 'TestNG Test',
                projectPath: project.path,
              ),
            ).then((options) {
              debugPrint('RunOptionsDialog returned: $options');
              if (options != null) {
                final stream = runTestNG(
                  project.path,
                  headless: options.isHeadless,
                  parallel: options.isParallel,
                  threads: options.parallelThreads,
                  browser: options.browser,
                );
                if (stream != null) {
                  _navigateToConsole(context, project.path, stream);
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Failed to start TestNG test. Project directory not found.',
                      ),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            });
          },
        ),
        PopupMenuItem<String>(
          value: 'maven_test',
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: const SizedBox(
            width: 180,
            child: Text(
              'Maven Test',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black87,
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
          onTap: () {
            debugPrint('Opening RunOptionsDialog for Maven Test');
            showDialog<RunOptions>(
              context: context,
              barrierDismissible: false,
              builder: (ctx) => RunOptionsDialog(
                runType: 'Maven Test',
                projectPath: project.path,
              ),
            ).then((options) {
              debugPrint('RunOptionsDialog returned: $options');
              if (options != null) {
                final stream = runMavenTest(
                  project.path,
                  headless: options.isHeadless,
                  parallel: options.isParallel,
                  threads: options.parallelThreads,
                  browser: options.browser,
                );
                _navigateToConsole(context, project.path, stream);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Test run cancelled')),
                );
              }
            });
          },
        ),
        PopupMenuItem<String>(
          value: 'run_all',
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: const SizedBox(
            width: 180,
            child: Text(
              'Run All',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black87,
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
          onTap: () {
            debugPrint('Opening RunOptionsDialog for Run All');
            showDialog<RunOptions>(
              context: context,
              barrierDismissible: false,
              builder: (ctx) => RunOptionsDialog(
                runType: 'Run All',
                projectPath: project.path,
              ),
            ).then((options) {
              debugPrint('RunOptionsDialog returned: $options');
              if (options != null) {
                final stream = runAll(
                  project.path,
                  headless: options.isHeadless,
                  parallel: options.isParallel,
                  threads: options.parallelThreads,
                  browser: options.browser,
                );
                _navigateToConsole(context, project.path, stream);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Test run cancelled')),
                );
              }
            });
          },
        ),
      ],
    );
  }

  // ================= DEBUG AS SUBMENU =================
  Future<String?> _showDebugAsSubmenu(
    BuildContext context,
    Offset position,
    Project project,
  ) {
    return showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx + 200, // Offset to the right
        position.dy + 28, // Offset down for Debug As (height of first item)
        position.dx + 201,
        position.dy + 29,
      ),
      color: Colors.white,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(color: Colors.grey.shade400, width: 0.5),
      ),
      items: [
        PopupMenuItem<String>(
          value: 'debug_test',
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: const SizedBox(
            width: 180,
            child: Text(
              'Debug Test',
              style: TextStyle(
                fontSize: 13,
                color: Colors.black87,
                fontWeight: FontWeight.normal,
              ),
            ),
          ),
          onTap: () {
            final stream = debugTest(project.path);
            _navigateToConsole(context, project.path, stream);
          },
        ),
      ],
    );
  }

  // ================= RUN TESTNG =================
  Stream<String>? runTestNG(
    String projectPath, {
    bool headless = false,
    bool parallel = false,
    int threads = 1,
    String? browser,
  }) {
    // Find testng.xml files in the project
    final projectDir = Directory(projectPath);
    if (!projectDir.existsSync()) {
      debugPrint('Project directory not found: $projectPath');
      return null;
    }

    // Search for testng.xml files
    final testNgFiles = projectDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('testng.xml'))
        .toList();

    if (testNgFiles.isEmpty) {
      debugPrint('No testng.xml files found in project');
      // Fallback to running all tests
      return MavenRunner.runMavenTestLive(
        projectPath,
        headless: headless,
        parallel: parallel,
        threadCount: threads,
        browser: browser,
      );
    }

    // Use the first testng.xml found
    final testNgXmlPath = testNgFiles.first.path;
    return MavenRunner.runTestNgXmlLive(
      projectPath,
      testNgXmlPath,
      headless: headless,
      parallel: parallel,
      threadCount: threads,
      browser: browser,
    );
  }

  // ================= RUN MAVEN TEST =================
  Stream<String> runMavenTest(
    String projectPath, {
    bool headless = false,
    bool parallel = false,
    int threads = 1,
    String? browser,
  }) {
    return MavenRunner.runMavenTestLive(
      projectPath,
      headless: headless,
      parallel: parallel,
      threadCount: threads,
      browser: browser,
    );
  }

  // ================= RUN ALL =================
  Stream<String> runAll(
    String projectPath, {
    bool headless = false,
    bool parallel = false,
    int threads = 1,
    String? browser,
  }) {
    // Run all tests using Maven
    return MavenRunner.runMavenTestLive(
      projectPath,
      headless: headless,
      parallel: parallel,
      threadCount: threads,
      browser: browser,
    );
  }

  // ================= DEBUG TEST =================
  Stream<String> debugTest(String projectPath) {
    // For now, same as running tests but could be extended with debug flags
    debugPrint('Debug mode: Running tests with debug flags');
    return MavenRunner.runMavenTestLive(projectPath);
  }

  // ================= NAVIGATE TO CONSOLE =================
  Future<void> _navigateToConsole(
    BuildContext context,
    String projectPath,
    Stream<String> stream,
  ) async {
    // Use the callback if available for proper navigation tracking
    if (widget.onNavigateToFullScreen != null) {
      await widget.onNavigateToFullScreen!(
        LiveExecutionScreen(
          logStream: stream,
          projectPath: projectPath,
          onExecutionComplete: (ExecutionResult result) {},
        ),
        'Projects',
      );
    } else {
      // Fallback to direct Navigator.push
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LiveExecutionScreen(
            logStream: stream,
            projectPath: projectPath,
            onExecutionComplete: (ExecutionResult result) {},
          ),
        ),
      );
    }

    if (mounted) {
      // Trigger the onRun callback to refresh data
      widget.onRun?.call('');
    }
  }

  // ================= RUN CONFIGURATIONS =================
  void _showRunConfigurations(BuildContext context, Project project) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Run Configurations'),
        content: Text(
          'Run configurations for "${project.name}"\n\nThis feature will allow you to configure test execution parameters.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // ================= PROJECT SETTINGS =================
  void _showProjectSettings(BuildContext context, Project project) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Project Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Project: ${project.name}'),
            const SizedBox(height: 8),
            Text('Path: ${project.path}'),
            const SizedBox(height: 8),
            Text('Type: ${project.type.name}'),
            const SizedBox(height: 8),
            Text('Created: ${project.createdAt.toString().split('.')[0]}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  // ================= REFRESH PROJECT =================
  void _refreshProject(BuildContext context, Project project) {
    final dir = Directory(project.path);
    if (!dir.existsSync()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Project directory not found.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Refreshed "${project.name}"'),
        duration: const Duration(seconds: 1),
      ),
    );
  }

  // ================= SHOW RUN OPTIONS / CONFIRMATION =================
  void _showRunOptionsAndExecute(
    BuildContext context,
    String runType,
    VoidCallback onConfirm, {
    required bool headless,
    required bool parallel,
    required int threads,
  }) {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Confirm $runType'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (headless) const Text('- Headless execution'),
            if (parallel) Text('- Parallel execution ($threads threads)'),
            if (!headless && !parallel) const Text('- Default settings'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Run'),
          ),
        ],
      ),
    ).then((ok) {
      if (ok == true) {
        debugPrint(
          'Executing $runType (headless=$headless, parallel=$parallel, threads=$threads)',
        );
        onConfirm();
      }
    });
  }
}

class _ImportWizardDialog extends StatefulWidget {
  final VoidCallback onImportMaven;
  final Function(Project) onCreate;

  const _ImportWizardDialog({
    required this.onImportMaven,
    required this.onCreate,
  });

  @override
  State<_ImportWizardDialog> createState() => _ImportWizardDialogState();
}

class _ImportWizardDialogState extends State<_ImportWizardDialog> {
  String? _selectedOption;
  final TextEditingController _filterController = TextEditingController();

  final Map<String, List<String>> _options = {
    'General': ['Existing Projects into Workspace', 'File System'],
    'Git': ['Projects from Git'],
    'Maven': [
      'Check out Maven Projects from SCM',
      'Existing Maven Projects',
      'Install or deploy an artifact to a Maven repository',
      'Materialize Maven Binary Project',
      'Materialize Maven Projects from SCM',
    ],
  };

  @override
  Widget build(BuildContext context) {
    final filterText = _filterController.text.toLowerCase();
    final filteredOptions = <String, List<String>>{};

    _options.forEach((key, value) {
      if (key.toLowerCase().contains(filterText)) {
        filteredOptions[key] = value;
      } else {
        final matchingChildren = value
            .where((v) => v.toLowerCase().contains(filterText))
            .toList();
        if (matchingChildren.isNotEmpty) {
          filteredOptions[key] = matchingChildren;
        }
      }
    });

    return AlertDialog(
      title: const Text('Import'),
      content: SizedBox(
        width: 500,
        height: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select an import source:'),
            const SizedBox(height: 8),
            TextField(
              controller: _filterController,
              decoration: const InputDecoration(
                hintText: 'type filter text',
                border: OutlineInputBorder(),
                isDense: true,
                contentPadding: EdgeInsets.all(8),
                prefixIcon: Icon(Icons.search, size: 18),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: ListView(
                  children: filteredOptions.entries.map((entry) {
                    return ExpansionTile(
                      key: PageStorageKey(entry.key),
                      initiallyExpanded: filterText.isNotEmpty,
                      leading: Icon(
                        Icons.folder,
                        size: 18,
                        color: Colors.amber.shade700,
                      ),
                      title: Text(
                        entry.key,
                        style: const TextStyle(fontSize: 14),
                      ),
                      children: entry.value.map((option) {
                        final isSelected = _selectedOption == option;
                        return ListTile(
                          visualDensity: VisualDensity.compact,
                          leading: const SizedBox(width: 12),
                          title: Row(
                            children: [
                              Icon(
                                _getIconForOption(entry.key),
                                size: 16,
                                color: _getColorForOption(entry.key),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  option,
                                  style: const TextStyle(fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          selected: isSelected,
                          selectedTileColor: const Color(0xFFCCE8FF),
                          onTap: () {
                            setState(() {
                              _selectedOption = option;
                            });
                          },
                        );
                      }).toList(),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('< Back'),
        ),
        TextButton(
          onPressed: _selectedOption != null
              ? () {
                  Navigator.pop(context);
                  if (_selectedOption == 'Existing Maven Projects' ||
                      _selectedOption == 'File System') {
                    widget.onImportMaven();
                  } else if (_selectedOption ==
                      'Existing Projects into Workspace') {
                    showDialog(
                      context: context,
                      builder: (ctx) => _EclipseImportProjectsDialog(
                        onCreate: widget.onCreate,
                      ),
                    );
                  } else if (_selectedOption == 'Projects from Git') {
                    showDialog(
                      context: context,
                      builder: (ctx) =>
                          _ImportFromGitDialog(onCreate: widget.onCreate),
                    );
                  } else if (_selectedOption ==
                          'Check out Maven Projects from SCM' ||
                      _selectedOption ==
                          'Materialize Maven Projects from SCM') {
                    showDialog(
                      context: context,
                      builder: (ctx) =>
                          _CloneUriDialog(onCreate: widget.onCreate),
                    );
                  } else if (_selectedOption ==
                      'Install or deploy an artifact to a Maven repository') {
                    showDialog(
                      context: context,
                      builder: (ctx) => const _MavenInstallDeployDialog(),
                    );
                  } else if (_selectedOption ==
                      'Materialize Maven Binary Project') {
                    showDialog(
                      context: context,
                      builder: (ctx) => _MavenMaterializeBinaryDialog(
                        onCreate: widget.onCreate,
                      ),
                    );
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Import for "$_selectedOption" is not implemented yet.',
                        ),
                      ),
                    );
                  }
                }
              : null,
          child: const Text('Next >'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        const TextButton(onPressed: null, child: Text('Finish')),
      ],
    );
  }

  IconData _getIconForOption(String category) {
    switch (category) {
      case 'Maven':
        return Icons.code;
      case 'Git':
        return Icons.source;
      case 'General':
        return Icons.folder_open;
      case 'Web':
        return Icons.web;
      default:
        return Icons.insert_drive_file_outlined;
    }
  }

  Color _getColorForOption(String category) {
    switch (category) {
      case 'Maven':
        return Colors.purple;
      case 'Git':
        return Colors.orange;
      case 'General':
        return Colors.blue;
      default:
        return Colors.grey.shade700;
    }
  }
}

class _EclipseSubmenuAnchor extends StatefulWidget {
  const _EclipseSubmenuAnchor({
    required this.label,
    required this.width,
    required this.onOpen,
  });

  final String label;
  final double width;
  final VoidCallback onOpen;

  @override
  State<_EclipseSubmenuAnchor> createState() => _EclipseSubmenuAnchorState();
}

class _EclipseSubmenuAnchorState extends State<_EclipseSubmenuAnchor> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) {
        setState(() => _hover = true);
        widget.onOpen();
      },
      onExit: (_) => setState(() => _hover = false),
      child: Container(
        color: _hover ? const Color(0xFFE8F2FE) : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: SizedBox(
          width: widget.width,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                widget.label,
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.black87,
                  fontWeight: FontWeight.normal,
                ),
              ),
              Icon(Icons.chevron_right, size: 16, color: Colors.grey.shade600),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImportFromGitDialog extends StatefulWidget {
  final Function(Project) onCreate;

  const _ImportFromGitDialog({required this.onCreate});

  @override
  State<_ImportFromGitDialog> createState() => _ImportFromGitDialogState();
}

class _ImportFromGitDialogState extends State<_ImportFromGitDialog> {
  String? _selectedSource; // 'local', 'uri', 'github'

  void _onNext() {
    final source = _selectedSource;
    Navigator.pop(context); // Close this dialog first

    if (source == 'local') {
      _importLocalRepository();
    } else if (source == 'uri') {
      showDialog(
        context: context,
        builder: (ctx) => _CloneUriDialog(onCreate: widget.onCreate),
      );
    } else if (source == 'github') {
      showDialog(
        context: context,
        builder: (ctx) => const _GitHubImportDialog(),
      );
    }
  }

  Future<void> _importLocalRepository() async {
    final result = await FilePicker.platform.getDirectoryPath(
      dialogTitle: 'Select existing local Git repository',
    );

    if (result != null) {
      final normalizedPath = p.normalize(result);
      final folderName = p.basename(normalizedPath);

      final isGitRepo = await Directory(
        p.join(normalizedPath, '.git'),
      ).exists();
      if (!isGitRepo) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('The selected directory is not a Git repository.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      widget.onCreate(
        Project(
          name: folderName,
          type: ProjectType.maven, // Assuming it's a maven project for now
          createdAt: DateTime.now(),
          path: normalizedPath,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Import Projects from Git'),
      content: SizedBox(
        width: 550,
        height: 320,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select a repository source:'),
            const SizedBox(height: 24),
            _buildSourceOption(
              key: 'local',
              icon: Icons.folder_copy_outlined,
              iconColor: Colors.blue.shade700,
              title: 'Existing local repository',
              subtitle:
                  'Used when the Git project is already cloned in your system. The IDE will search and import it from your local machine.',
            ),
            _buildSourceOption(
              key: 'uri',
              icon: Icons.link,
              iconColor: Colors.orange.shade700,
              title: 'Clone URI',
              subtitle:
                  'Used when you have a Git repository URL (HTTPS/SSH). The IDE will clone the project from the remote Git server.',
            ),
            _buildSourceOption(
              key: 'github',
              icon: Icons.cloud_download_outlined,
              iconColor: Colors.purple.shade700,
              title: 'GitHub',
              subtitle:
                  'Used to directly connect to your GitHub account and import repositories.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('< Back'),
        ),
        TextButton(
          onPressed: _selectedSource != null ? _onNext : null,
          child: const Text('Next >'),
        ),
        const TextButton(onPressed: null, child: Text('Finish')),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  Widget _buildSourceOption({
    required String key,
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
  }) {
    final isSelected = _selectedSource == key;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: ListTile(
        leading: Icon(icon, color: iconColor, size: 36),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
        selected: isSelected,
        selectedTileColor: const Color(0xFFE8F2FE),
        onTap: () => setState(() => _selectedSource = key),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(6),
          side: BorderSide(
            color: isSelected ? Colors.blue.shade600 : Colors.grey.shade300,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
      ),
    );
  }
}

class _GitHubImportDialog extends StatelessWidget {
  const _GitHubImportDialog();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Import from GitHub'),
      content: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.code, size: 48, color: Colors.purple),
          SizedBox(height: 16),
          Text(
            'This feature is not yet implemented.',
            textAlign: TextAlign.center,
          ),
          SizedBox(height: 8),
          Text(
            'Connecting to GitHub to browse and import your repositories will be available in a future update.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('OK'),
        ),
      ],
    );
  }
}

class _CloneUriDialog extends StatefulWidget {
  final Function(Project) onCreate;

  const _CloneUriDialog({required this.onCreate});

  @override
  State<_CloneUriDialog> createState() => _CloneUriDialogState();
}

class _CloneUriDialogState extends State<_CloneUriDialog> {
  final _formKey = GlobalKey<FormState>();
  final _uriController = TextEditingController();
  final _directoryController = TextEditingController();
  bool _isCloning = false;

  @override
  void initState() {
    super.initState();
    _setDefaultDirectory();
  }

  Future<void> _setDefaultDirectory() async {
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      _directoryController.text = p.join(docsDir.path, 'desktopapp');
    } catch (e) {
      debugPrint("Could not get documents directory: $e");
    }
  }

  Future<void> _browse() async {
    final path = await FilePicker.platform.getDirectoryPath();
    if (path != null) {
      setState(() {
        _directoryController.text = path;
      });
    }
  }

  Future<void> _clone() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isCloning = true;
    });

    try {
      final uri = _uriController.text.trim();
      final parentDir = _directoryController.text.trim();

      String projectName = p.basename(uri);
      if (projectName.endsWith('.git')) {
        projectName = projectName.substring(0, projectName.length - 4);
      }
      final targetPath = p.join(parentDir, projectName);

      if (await Directory(targetPath).exists()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Directory "$projectName" already exists.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final result = await Process.run('git', ['clone', uri, targetPath]);

      if (result.exitCode == 0) {
        widget.onCreate(
          Project(
            name: projectName,
            path: targetPath,
            type: ProjectType.maven,
            createdAt: DateTime.now(),
          ),
        );
        if (mounted) Navigator.pop(context);
      } else {
        if (mounted) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Clone Failed'),
              content: SingleChildScrollView(
                child: Text(
                  'Git command failed with exit code ${result.exitCode}.\n\nError:\n${result.stderr}',
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Clone Error'),
            content: Text(
              'An error occurred. Make sure Git is installed and in your system\'s PATH.\n\nDetails: $e',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isCloning = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Clone Git Repository'),
      content: SizedBox(
        width: 550,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _uriController,
                decoration: const InputDecoration(
                  labelText: 'URI',
                  hintText: 'https://github.com/user/repo.git',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'URI cannot be empty.';
                  }
                  if (!value.startsWith('http') && !value.startsWith('git@')) {
                    return 'Please enter a valid Git URI.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),
              const Text('Directory:'),
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _directoryController,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                        contentPadding: EdgeInsets.all(12),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Directory cannot be empty.';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    onPressed: _browse,
                    child: const Text('Browse...'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isCloning ? null : _clone,
          child: _isCloning
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Clone'),
        ),
      ],
    );
  }
}

class _MavenInstallDeployDialog extends StatefulWidget {
  const _MavenInstallDeployDialog();

  @override
  State<_MavenInstallDeployDialog> createState() =>
      _MavenInstallDeployDialogState();
}

class _MavenInstallDeployDialogState extends State<_MavenInstallDeployDialog> {
  bool _isDeploy = false; // false = install, true = deploy
  final _formKey = GlobalKey<FormState>();

  final _artifactController = TextEditingController();
  final _groupIdController = TextEditingController();
  final _artifactIdController = TextEditingController();
  final _versionController = TextEditingController();
  final _packagingController = TextEditingController(text: 'jar');
  final _classifierController = TextEditingController();

  // Deploy specific
  final _repoUrlController = TextEditingController();
  final _repoIdController = TextEditingController();

  bool _isExecuting = false;

  Future<void> _pickArtifact() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles();
    if (result != null) {
      setState(() {
        _artifactController.text = result.files.single.path!;
      });
    }
  }

  Future<void> _execute() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isExecuting = true);

    try {
      final args = <String>[
        _isDeploy ? 'deploy:deploy-file' : 'install:install-file',
        '-Dfile=${_artifactController.text}',
        '-DgroupId=${_groupIdController.text}',
        '-DartifactId=${_artifactIdController.text}',
        '-Dversion=${_versionController.text}',
        '-Dpackaging=${_packagingController.text}',
      ];

      if (_classifierController.text.isNotEmpty) {
        args.add('-Dclassifier=${_classifierController.text}');
      }

      if (_isDeploy) {
        args.add('-Durl=${_repoUrlController.text}');
        args.add('-DrepositoryId=${_repoIdController.text}');
      }

      // Execute mvn command
      final result = await Process.run('mvn', args, runInShell: true);

      if (!mounted) return;

      if (result.exitCode == 0) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isDeploy
                  ? 'Artifact deployed successfully.'
                  : 'Artifact installed successfully.',
            ),
          ),
        );
      } else {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Error'),
            content: SingleChildScrollView(
              child: Text('${result.stderr}\n${result.stdout}'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Execution failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExecuting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Install or Deploy Artifact'),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Mode Selection
                Row(
                  children: [
                    Expanded(
                      child: RadioListTile<bool>(
                        title: const Text('Install to local repository'),
                        value: false,
                        groupValue: _isDeploy,
                        onChanged: (v) => setState(() => _isDeploy = v!),
                      ),
                    ),
                    Expanded(
                      child: RadioListTile<bool>(
                        title: const Text('Deploy to remote repository'),
                        value: true,
                        groupValue: _isDeploy,
                        onChanged: (v) => setState(() => _isDeploy = v!),
                      ),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 8),

                // Artifact File
                const Text(
                  'Artifact file:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _artifactController,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          isDense: true,
                          hintText: 'Path to jar/war file',
                        ),
                        validator: (v) =>
                            v?.isEmpty == true ? 'Required' : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _pickArtifact,
                      child: const Text('Browse...'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Coordinates
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _groupIdController,
                        decoration: const InputDecoration(
                          labelText: 'Group Id',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            v?.isEmpty == true ? 'Required' : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _artifactIdController,
                        decoration: const InputDecoration(
                          labelText: 'Artifact Id',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            v?.isEmpty == true ? 'Required' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _versionController,
                        decoration: const InputDecoration(
                          labelText: 'Version',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            v?.isEmpty == true ? 'Required' : null,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _packagingController,
                        decoration: const InputDecoration(
                          labelText: 'Packaging',
                          border: OutlineInputBorder(),
                        ),
                        validator: (v) =>
                            v?.isEmpty == true ? 'Required' : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: _classifierController,
                  decoration: const InputDecoration(
                    labelText: 'Classifier (optional)',
                    border: OutlineInputBorder(),
                  ),
                ),

                if (_isDeploy) ...[
                  const SizedBox(height: 16),
                  const Text(
                    'Remote Repository:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _repoUrlController,
                    decoration: const InputDecoration(
                      labelText: 'Repository URL',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => _isDeploy && (v?.isEmpty ?? true)
                        ? 'Required for deploy'
                        : null,
                  ),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _repoIdController,
                    decoration: const InputDecoration(
                      labelText: 'Repository ID',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => _isDeploy && (v?.isEmpty ?? true)
                        ? 'Required for deploy'
                        : null,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isExecuting ? null : _execute,
          child: _isExecuting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Finish'),
        ),
      ],
    );
  }
}

class _MavenMaterializeBinaryDialog extends StatefulWidget {
  final Function(Project) onCreate;
  const _MavenMaterializeBinaryDialog({required this.onCreate});

  @override
  State<_MavenMaterializeBinaryDialog> createState() =>
      _MavenMaterializeBinaryDialogState();
}

class _MavenMaterializeBinaryDialogState
    extends State<_MavenMaterializeBinaryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _groupIdController = TextEditingController();
  final _artifactIdController = TextEditingController();
  final _versionController = TextEditingController();
  final _packagingController = TextEditingController(text: 'jar');
  final _classifierController = TextEditingController();

  bool _isExecuting = false;

  Future<void> _materialize() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isExecuting = true);

    final groupId = _groupIdController.text;
    final artifactId = _artifactIdController.text;
    final version = _versionController.text;
    final packaging = _packagingController.text;
    final classifier = _classifierController.text;
    String? projectPath;

    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final workspacePath = p.join(docsDir.path, 'desktopapp');
      projectPath = p.join(workspacePath, artifactId);

      if (await Directory(projectPath).exists()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Project "$artifactId" already exists.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      await Directory(projectPath).create(recursive: true);

      final artifactCoordinates =
          '$groupId:$artifactId:$version${packaging.isNotEmpty ? ':$packaging' : ''}${classifier.isNotEmpty ? ':$classifier' : ''}';

      final args = [
        'dependency:unpack',
        '-Dartifact=$artifactCoordinates',
        '-DoutputDirectory=$projectPath',
      ];

      final result = await Process.run('mvn', args, runInShell: true);

      if (!mounted) return;

      if (result.exitCode == 0) {
        await createProjectStructure(
          artifactId,
          projectRootPath: projectPath,
          packageName: groupId,
          createDefaultPackage: false,
          createSourceFolders: false,
        );

        widget.onCreate(
          Project(
            name: artifactId,
            path: projectPath,
            type: ProjectType.maven,
            createdAt: DateTime.now(),
          ),
        );
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Project "$artifactId" created.')),
        );
      } else {
        try {
          await Directory(projectPath).delete(recursive: true);
        } catch (e) {
          debugPrint('Failed to clean up directory: $e');
        }
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Error'),
            content: SingleChildScrollView(
              child: Text(
                'Failed to materialize artifact.\n\n${result.stderr}\n${result.stdout}',
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (projectPath != null && await Directory(projectPath).exists()) {
        try {
          await Directory(projectPath).delete(recursive: true);
        } catch (e) {
          debugPrint('Failed to clean up directory: $e');
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Execution failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExecuting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Materialize Maven Binary Project'),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _groupIdController,
                decoration: const InputDecoration(
                  labelText: 'Group ID',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v?.isEmpty == true ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _artifactIdController,
                decoration: const InputDecoration(
                  labelText: 'Artifact ID',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v?.isEmpty == true ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _versionController,
                decoration: const InputDecoration(
                  labelText: 'Version',
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v?.isEmpty == true ? 'Required' : null,
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _packagingController,
                decoration: const InputDecoration(
                  labelText: 'Packaging (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _classifierController,
                decoration: const InputDecoration(
                  labelText: 'Classifier (optional)',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isExecuting ? null : _materialize,
          child: _isExecuting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Finish'),
        ),
      ],
    );
  }
}

class _EclipseImportProjectsDialog extends StatefulWidget {
  final Function(Project) onCreate;

  const _EclipseImportProjectsDialog({required this.onCreate});

  @override
  State<_EclipseImportProjectsDialog> createState() =>
      _EclipseImportProjectsDialogState();
}

class _EclipseImportProjectsDialogState
    extends State<_EclipseImportProjectsDialog> {
  bool _selectRootDirectory = true;
  final TextEditingController _pathController = TextEditingController();
  final List<String> _discoveredProjects = [];
  final Set<String> _selectedProjects = {};
  bool _isScanning = false;

  // Options
  bool _searchNested = false;
  bool _copyProjects = false;
  bool _closeProjects = false;
  bool _hideExisting = true;
  bool _addToWorkingSet = false;

  Future<void> _browseDirectory() async {
    final path = await FilePicker.platform.getDirectoryPath();
    if (path != null) {
      setState(() {
        _pathController.text = path;
        _scanForProjects(path);
      });
    }
  }

  Future<void> _scanForProjects(String path) async {
    setState(() {
      _isScanning = true;
      _discoveredProjects.clear();
      _selectedProjects.clear();
    });

    try {
      final dir = Directory(path);
      if (await dir.exists()) {
        await for (final entity in dir.list()) {
          if (entity is Directory) {
            // In a real scenario, check for .project or pom.xml
            _discoveredProjects.add(entity.path);
            _selectedProjects.add(entity.path);
          }
        }
      }
    } catch (e) {
      debugPrint('Error scanning: $e');
    } finally {
      setState(() {
        _isScanning = false;
      });
    }
  }

  void _finish() {
    for (final projectPath in _selectedProjects) {
      final name = p.basename(projectPath);
      // Note: If _copyProjects is true, you would copy the folder to workspace here.
      widget.onCreate(
        Project(
          name: name,
          path: projectPath,
          type: ProjectType.maven,
          createdAt: DateTime.now(),
        ),
      );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Import Projects'),
      contentPadding: EdgeInsets.zero,
      content: SizedBox(
        width: 600,
        height: 550,
        child: Column(
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              color: Colors.white,
              child: const Text(
                'Select a directory to search for existing Eclipse projects.',
                style: TextStyle(fontSize: 13),
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Root Directory
                    Row(
                      children: [
                        Radio<bool>(
                          value: true,
                          groupValue: _selectRootDirectory,
                          onChanged: (v) =>
                              setState(() => _selectRootDirectory = v!),
                        ),
                        const Text('Select root directory:'),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _pathController,
                            enabled: _selectRootDirectory,
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              isDense: true,
                              contentPadding: EdgeInsets.all(8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: _selectRootDirectory
                              ? _browseDirectory
                              : null,
                          child: const Text('Browse...'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    // Archive File
                    Row(
                      children: [
                        Radio<bool>(
                          value: false,
                          groupValue: _selectRootDirectory,
                          onChanged: (v) =>
                              setState(() => _selectRootDirectory = v!),
                        ),
                        const Text('Select archive file:'),
                        const SizedBox(width: 22),
                        Expanded(
                          child: TextField(
                            enabled: !_selectRootDirectory,
                            decoration: const InputDecoration(
                              border: OutlineInputBorder(),
                              isDense: true,
                              contentPadding: EdgeInsets.all(8),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: !_selectRootDirectory ? () {} : null,
                          child: const Text('Browse...'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Projects:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade400),
                          color: Colors.white,
                        ),
                        child: _isScanning
                            ? const Center(child: CircularProgressIndicator())
                            : _discoveredProjects.isEmpty
                            ? const Center(
                                child: Text(
                                  'No projects found',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              )
                            : ListView.builder(
                                itemCount: _discoveredProjects.length,
                                itemBuilder: (context, index) {
                                  final path = _discoveredProjects[index];
                                  final name = p.basename(path);
                                  final isSelected = _selectedProjects.contains(
                                    path,
                                  );
                                  return CheckboxListTile(
                                    value: isSelected,
                                    title: Text(
                                      '$name ($path)',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    controlAffinity:
                                        ListTileControlAffinity.leading,
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    onChanged: (val) {
                                      setState(() {
                                        if (val == true) {
                                          _selectedProjects.add(path);
                                        } else {
                                          _selectedProjects.remove(path);
                                        }
                                      });
                                    },
                                  );
                                },
                              ),
                      ),
                    ),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () => setState(
                            () => _selectedProjects.addAll(_discoveredProjects),
                          ),
                          child: const Text('Select All'),
                        ),
                        TextButton(
                          onPressed: () =>
                              setState(() => _selectedProjects.clear()),
                          child: const Text('Deselect All'),
                        ),
                        TextButton(
                          onPressed: () {
                            if (_pathController.text.isNotEmpty) {
                              _scanForProjects(_pathController.text);
                            }
                          },
                          child: const Text('Refresh'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Options:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    _buildOption('Search for nested projects', _searchNested, (
                      v,
                    ) {
                      setState(() => _searchNested = v!);
                    }),
                    _buildOption(
                      'Copy projects into workspace',
                      _copyProjects,
                      (v) {
                        setState(() => _copyProjects = v!);
                      },
                    ),
                    _buildOption(
                      'Close newly imported projects',
                      _closeProjects,
                      (v) {
                        setState(() => _closeProjects = v!);
                      },
                    ),
                    _buildOption(
                      'Hide projects that already exist in the workspace',
                      _hideExisting,
                      (v) {
                        setState(() => _hideExisting = v!);
                      },
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Working sets',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    _buildOption(
                      'Add project to working sets',
                      _addToWorkingSet,
                      (v) {
                        setState(() => _addToWorkingSet = v!);
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('< Back'),
        ),
        const TextButton(onPressed: null, child: Text('Next >')),
        ElevatedButton(
          onPressed: _selectedProjects.isNotEmpty ? _finish : null,
          child: const Text('Finish'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    );
  }

  Widget _buildOption(String label, bool value, ValueChanged<bool?> onChanged) {
    return SizedBox(
      height: 24,
      child: Row(
        children: [
          Checkbox(value: value, onChanged: onChanged),
          Text(label, style: const TextStyle(fontSize: 13)),
        ],
      ),
    );
  }
}
