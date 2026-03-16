import 'dart:convert';
import 'dart:io';

class WorkspaceManager {
  static final Directory workspaceDir =
      Directory('${Directory.current.path}\\AutoSuitWorkspace');

  static final File projectsFile =
      File('${workspaceDir.path}\\projects.json');

  /// Initialize workspace on app start
  static Future<void> init() async {
    if (!workspaceDir.existsSync()) {
      workspaceDir.createSync(recursive: true);
    }

    if (!projectsFile.existsSync()) {
      projectsFile.writeAsStringSync(
        jsonEncode({'projects': []}),
      );
    }
  }

  /// Load projects after restart
  static List<String> loadProjects() {
    final json =
        jsonDecode(projectsFile.readAsStringSync()) as Map<String, dynamic>;

    return List<String>.from(
      json['projects'].map((p) => p['path']),
    );
  }

  /// Save project when created/imported
  static void addProject(String name, String path) {
    final json =
        jsonDecode(projectsFile.readAsStringSync()) as Map<String, dynamic>;

    json['projects'].add({
      'name': name,
      'path': path,
    });

    projectsFile.writeAsStringSync(jsonEncode(json));
  }

  /// Remove project
  static void removeProject(String path) {
    final json =
        jsonDecode(projectsFile.readAsStringSync()) as Map<String, dynamic>;

    json['projects']
        .removeWhere((p) => p['path'].toString() == path);

    projectsFile.writeAsStringSync(jsonEncode(json));
  }
}
