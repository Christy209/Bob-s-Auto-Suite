import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import '../execution/models/run_configuration.dart';

class RunConfigurationService {
  static Future<File> _getConfigFile(String projectPath) async {
    final dir = Directory(p.join(projectPath, '.metadata'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return File(p.join(dir.path, 'run_configurations.json'));
  }

  static Future<List<RunConfiguration>> loadConfigurations(
    String projectPath,
  ) async {
    try {
      final file = await _getConfigFile(projectPath);
      if (!await file.exists()) return [];

      final content = await file.readAsString();
      final List<dynamic> jsonList = jsonDecode(content);
      return jsonList.map((e) => RunConfiguration.fromJson(e)).toList();
    } catch (e) {
      // Return empty list on error or first run
      return [];
    }
  }

  static Future<void> saveConfigurations(
    String projectPath,
    List<RunConfiguration> configs,
  ) async {
    try {
      final file = await _getConfigFile(projectPath);
      final jsonList = configs.map((e) => e.toJson()).toList();
      await file.writeAsString(jsonEncode(jsonList));
    } catch (e) {
      print('Error saving run configurations: $e');
    }
  }
}
