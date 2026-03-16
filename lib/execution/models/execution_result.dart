// lib/execution/models/execution_result.dart
class TestResult {
  final String name;
  final String status; // passed, failed, skipped
  final double duration;
  final String? error;
  final String? timestamp; // optional timestamp

  TestResult({
    required this.name,
    required this.status,
    required this.duration,
    this.error,
    this.timestamp,
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'status': status,
        'duration': duration,
        'error': error,
        'timestamp': timestamp,
      };

  factory TestResult.fromJson(Map<String, dynamic> json) => TestResult(
        name: json['name'],
        status: json['status'],
        duration: (json['duration'] ?? 0).toDouble(),
        error: json['error'],
        timestamp: json['timestamp'],
      );
}

class ExecutionResult {
  final String projectPath; // 🔥 MUST HAVE
  final int totalTests;
  final int passed;
  final int failed;
  final int skipped;
  final double duration;
  final List<TestResult> testResults;
  final String timestamp;

  ExecutionResult({
    required this.projectPath, // 🔥 REQUIRED
    required this.totalTests,
    required this.passed,
    required this.failed,
    required this.skipped,
    required this.duration,
    required this.testResults,
    String? timestamp,
  }) : timestamp = timestamp ?? DateTime.now().toIso8601String();

  Map<String, dynamic> toJson() => {
        'projectPath': projectPath,
        'totalTests': totalTests,
        'passed': passed,
        'failed': failed,
        'skipped': skipped,
        'duration': duration,
        'timestamp': timestamp,
        'testResults': testResults.map((t) => t.toJson()).toList(),
      };

  factory ExecutionResult.fromJson(Map<String, dynamic> json) => ExecutionResult(
        projectPath: json['projectPath'] ?? '',
        totalTests: json['totalTests'] ?? 0,
        passed: json['passed'] ?? 0,
        failed: json['failed'] ?? 0,
        skipped: json['skipped'] ?? 0,
        duration: (json['duration'] ?? 0).toDouble(),
        testResults: (json['testResults'] as List<dynamic>?)
                ?.map((e) => TestResult.fromJson(e))
                .toList() ??
            [],
        timestamp: json['timestamp'],
      );
}
