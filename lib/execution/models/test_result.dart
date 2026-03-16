// lib/execution/models/test_result.dart
class TestResult {
  final String name;
  final String status;
  final double duration;
  final String? error;

  TestResult({
    required this.name,
    required this.status,
    required this.duration,
    this.error,
  });

  factory TestResult.fromJson(Map<String, dynamic> json) {
    return TestResult(
      name: json['name'] ?? 'Unnamed Test',
      status: json['status'] ?? 'SKIPPED',
      duration: (json['duration'] ?? 0).toDouble(),
      error: json['error'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'status': status,
      'duration': duration,
      'error': error,
    };
  }
}
