import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../projects/project_model.dart';
import '../execution/models/execution_result.dart';
import 'package:xml/xml.dart';

class WorkspaceService {
  static late Directory _workspaceDir;
  static late File _workspaceFile;

  /// All projects in the workspace
  static List<Project> projects = [];

  /// Global notifier for the latest execution
  static final ValueNotifier<ExecutionResult?> lastExecution =
      ValueNotifier<ExecutionResult?>(null);

  /// Map of executions per project path
  static final Map<String, List<ExecutionResult>> _executions = {};

  /// Project-specific notifiers for UI updates
  static final Map<String, ValueNotifier<ExecutionResult?>> _projectNotifiers =
      {};

  /// Map of logs per project path (only the last execution)
  static final Map<String, List<String>> _lastExecutionLogs = {};

  static void saveLogs(String projectPath, List<String> logs) {
    _lastExecutionLogs[projectPath] = List.from(logs);
    // Persist logs to disk so they survive app restarts
    try {
      final file = File('$projectPath/.last_execution.log');
      file.writeAsStringSync(logs.join('\n'));
    } catch (e) {
      debugPrint("Failed to save logs to disk: $e");
    }
  }

  static List<String> getLogs(String projectPath) {
    // 1. Check in-memory cache first
    if (_lastExecutionLogs.containsKey(projectPath)) {
      return _lastExecutionLogs[projectPath]!;
    }

    // 2. If not in memory, try loading from disk
    try {
      final file = File('$projectPath/.last_execution.log');
      if (file.existsSync()) {
        final lines = file.readAsLinesSync();
        // Cache it in memory for next time
        _lastExecutionLogs[projectPath] = lines;
        return lines;
      }
    } catch (e) {
      debugPrint("Failed to load logs from disk: $e");
    }

    // 3. If not found anywhere, return empty
    return [];
  }

  // ================= INIT =================
  static Future<void> init() async {
    final docDir = await getApplicationDocumentsDirectory();

    _workspaceDir = Directory('${docDir.path}/BobAutoSuit');
    if (!_workspaceDir.existsSync()) {
      _workspaceDir.createSync(recursive: true);
    }

    _workspaceFile = File('${_workspaceDir.path}/workspace.json');
    if (!_workspaceFile.existsSync()) {
      _workspaceFile.writeAsStringSync(
        jsonEncode({"projects": [], "executions": {}}),
      );
    }

    await loadProjects();

    // Set global lastExecution
    ExecutionResult? latest;
    for (final list in _executions.values) {
      for (final exec in list) {
        if (latest == null ||
            DateTime.tryParse(exec.timestamp)?.isAfter(
                  DateTime.tryParse(latest.timestamp) ?? DateTime(0),
                ) ==
                true) {
          latest = exec;
        }
      }
    }
    lastExecution.value = latest;
  }

  // ================= LOAD =================
  static Future<List<Project>> loadProjects() async {
    if (!_workspaceFile.existsSync()) {
      projects = [];
      return projects;
    }

    final jsonContent = jsonDecode(_workspaceFile.readAsStringSync());
    final List list = jsonContent['projects'] ?? [];

    projects = list.map<Project>((e) {
      if (e is String) {
        final name = e.split(Platform.pathSeparator).last;
        return Project(
          name: name,
          path: e,
          type: ProjectType.maven,
          createdAt: DateTime.now(),
        );
      }
      if (e is Map<String, dynamic>) {
        return Project.fromJson(e);
      }
      throw Exception("Invalid project data");
    }).toList();

    // Load previous executions
    final Map<String, dynamic>? execJson = jsonContent['executions'] != null
        ? Map<String, dynamic>.from(jsonContent['executions'])
        : null;

    if (execJson != null) {
      _executions.clear();
      execJson.forEach((path, data) {
        try {
          if (data is List) {
            final list = data
                .map(
                  (e) => ExecutionResult.fromJson(Map<String, dynamic>.from(e)),
                )
                .toList();
            _executions[path] = list;
          }
        } catch (_) {}
      });
    }

    return projects;
  }

  // ================= SAVE =================
  static void _save() {
    final execJson = _executions.map(
      (k, v) => MapEntry(k, v.map((e) => e.toJson()).toList()),
    );

    _workspaceFile.writeAsStringSync(
      jsonEncode({
        "projects": projects.map((e) => e.toJson()).toList(),
        "executions": execJson,
      }),
    );
  }

  // ================= PROJECT MANAGEMENT =================
  static void addProject(Project project) {
    projects.add(project);
    _save();
  }

  static Future<void> deleteProject({
    required Project project,
    required bool deleteFromDisk,
  }) async {
    projects.removeWhere((p) => p.path == project.path);
    _executions.remove(project.path);
    _projectNotifiers.remove(project.path);
    _save();

    if (deleteFromDisk) {
      final dir = Directory(project.path);
      if (await dir.exists()) {
        await dir.delete(recursive: true);
      }
    }
  }

  // ================= GETTERS =================
  static ExecutionResult? getLastExecutionForProject(String projectPath) {
    final list = _executions[projectPath];
    return (list != null && list.isNotEmpty) ? list.last : null;
  }

  static ValueNotifier<ExecutionResult?> getNotifier(String projectPath) {
    return _projectNotifiers.putIfAbsent(projectPath, () {
      return ValueNotifier<ExecutionResult?>(
        getLastExecutionForProject(projectPath),
      );
    });
  }

  static List<ExecutionResult> getExecutionsForProject(String projectPath) {
    return _executions[projectPath] ?? [];
  }

  static void clearHistory(String projectPath) {
    _executions.remove(projectPath);
    _projectNotifiers[projectPath]?.value = null;
    _save();
  }

  static void addExecution(String projectPath, ExecutionResult result) {
    _executions.putIfAbsent(projectPath, () => []);
    _executions[projectPath]!.add(result);

    lastExecution.value = result;
    if (_projectNotifiers.containsKey(projectPath)) {
      _projectNotifiers[projectPath]!.value = result;
    }

    _save();
  }

  // ================= PARSE TESTNG XML =================
  static bool reloadProjectExecutionsFromXml(String projectPath) {
    final xmlFile = File(
      '$projectPath/target/surefire-reports/testng-results.xml',
    );

    if (!xmlFile.existsSync()) {
      debugPrint('❌ No TestNG XML found at $projectPath');
      return false;
    }

    try {
      final xml = XmlDocument.parse(xmlFile.readAsStringSync());

      // Filter out configuration methods (like @Before, @After) which have is-config="true"
      final tests = xml
          .findAllElements('test-method')
          .where((e) => e.getAttribute('is-config') != 'true')
          .map((e) {
            final className = e.parent?.getAttribute('name') ?? 'UnknownClass';
            final methodName = e.getAttribute('name') ?? 'Unnamed Test';

            String finalName = '$className.$methodName';

            // Handle tests with parameters (from data providers) to create unique names
            final paramsElement = e.getElement('params');
            if (paramsElement != null) {
              final paramValues = paramsElement.findElements('param').map((p) {
                return p.getElement('value')?.innerText.trim() ?? '';
              });
              // Append params only if they are not all empty strings
              if (paramValues.any((s) => s.isNotEmpty)) {
                finalName += '(${paramValues.join(', ')})';
              }
            }

            return TestResult(
              name: finalName,
              status: e.getAttribute('status') ?? 'skipped',
              duration:
                  double.parse(e.getAttribute('duration-ms') ?? '0') / 1000,
              error: e.getElement('exception')?.text,
              timestamp: DateTime.now().toIso8601String(),
            );
          })
          .toList();

      // Recalculate counts based on the filtered tests to ensure accuracy,
      // ignoring the potentially misleading summary attributes from the root tag.
      int passed = 0;
      int failed = 0;
      int skipped = 0;

      for (final t in tests) {
        final s = t.status.toUpperCase();
        if (s == 'PASS') {
          passed++;
        } else if (s == 'FAIL') {
          failed++;
        } else {
          skipped++;
        }
      }
      final total = tests.length;

      final result = ExecutionResult(
        projectPath: projectPath,
        totalTests: total,
        passed: passed,
        failed: failed,
        skipped: skipped,
        testResults: tests,
        timestamp: DateTime.now().toIso8601String(),
        duration: tests.fold<double>(0, (p, e) => p + e.duration),
      );

      addExecution(projectPath, result);

      debugPrint(
        '✅ Reloaded TestNG XML for $projectPath: Total=$total, Passed=$passed, Failed=$failed, Skipped=$skipped',
      );
      return true;
    } catch (e) {
      debugPrint('❌ Failed to parse TestNG XML: $e');
      return false;
    }
  }
}
