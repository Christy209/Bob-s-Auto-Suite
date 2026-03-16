
import 'package:flutter/foundation.dart';

@immutable
class TestExecutionSummary {
  final String projectName;
  final int totalTests;
  final int passed;
  final int failed;
  final int errors;
  final int skipped;
  final double time;
  final DateTime executionDate;

  const TestExecutionSummary({
    required this.projectName,
    required this.totalTests,
    this.passed = 0,
    this.failed = 0,
    this.errors = 0,
    this.skipped = 0,
    required this.time,
    required this.executionDate,
  });

  // A simple factory to create an empty/initial summary
  factory TestExecutionSummary.initial(String projectName) {
    return TestExecutionSummary(
      projectName: projectName,
      totalTests: 0,
      time: 0.0,
      executionDate: DateTime.now(),
    );
  }

  // Method to create a new summary by adding another summary's results
  TestExecutionSummary TestExecutionSummarycopyWith(TestExecutionSummary other) {
    return TestExecutionSummary(
      projectName: projectName, // Keep the original project name
      totalTests: totalTests + other.totalTests,
      passed: passed + other.passed,
      failed: failed + other.failed,
      errors: errors + other.errors,
      skipped: skipped + other.skipped,
      time: time + other.time,
      executionDate: executionDate, // Keep the original start time
    );
  }
}
