import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;
import '../models/allure_models.dart';

class AllureService {
  /// Scans the project's target/allure-results folder for *-result.json files
  static Future<List<AllureTestResult>> loadResults(String projectPath) async {
    final resultsDir = Directory(
      p.join(projectPath, 'target', 'allure-results'),
    );

    if (!await resultsDir.exists()) {
      return [];
    }

    final List<AllureTestResult> results = [];

    try {
      await for (final entity in resultsDir.list()) {
        if (entity is File && entity.path.endsWith('-result.json')) {
          try {
            final content = await entity.readAsString();
            final json = jsonDecode(content);
            results.add(AllureTestResult.fromJson(json));
          } catch (e) {
            // Ignore malformed files
            print('Error parsing allure result: $e');
          }
        }
      }
    } catch (e) {
      print('Error listing allure directory: $e');
    }

    return results;
  }
}
