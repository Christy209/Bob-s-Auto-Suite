import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:desktopapp/core/models/test_execution_summary.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:xml/xml.dart';

/// Service to handle the execution of Maven test suites and parse the results.
class TestExecutionService {
  /// Runs the Maven test suite and returns a summary of the results.
  ///
  /// [onLog] can be used to stream live logs from the Maven process.
  Future<TestExecutionSummary> runTestSuite(
    String projectPath, {
    String? suiteXmlFile,
    void Function(String log)? onLog,
  }) async {
    return _runMaven(
      projectPath,
      suiteXmlFile,
      onLog: onLog,
    );
  }

  /// Runs a specific test method and returns a summary of the results.
  ///
  /// [onLog] can be used to stream live logs from the Maven process.
  Future<TestExecutionSummary> runSingleTest(
    String projectPath,
    String testName, {
    void Function(String log)? onLog,
  }) async {
    return _runMaven(
      projectPath,
      null,
      singleTest: testName,
      onLog: onLog,
    );
  }

  Future<TestExecutionSummary> _runMaven(
    String projectPath,
    String? suiteXmlFile, {
    String? singleTest,
    void Function(String log)? onLog,
  }) async {
    final projectName = p.basename(projectPath);
    try {
      final String executable = Platform.isWindows ? 'mvn.cmd' : 'mvn';
      final List<String> args = ['test'];

      if (singleTest != null) {
        args.add('-Dtest=$singleTest');
      }

      if (suiteXmlFile != null && suiteXmlFile.isNotEmpty) {
        args.add('-Dsurefire.suiteXmlFiles=$suiteXmlFile');
      }

      onLog?.call('INFO: Starting Maven execution: $executable ${args.join(' ')}');

      final Process process = await Process.start(
        executable,
        args,
        workingDirectory: projectPath,
        runInShell: true,
      );

      // Forward stdout and stderr to the onLog callback
      final logSubscription = process.stdout
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(onLog);
      final errorLogSubscription = process.stderr
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen((line) => onLog?.call('[ERROR] $line'));

      final int exitCode = await process.exitCode;

      // Clean up subscriptions
      await logSubscription.cancel();
      await errorLogSubscription.cancel();

      if (exitCode == 0) {
        onLog?.call('INFO: Build successful. Parsing test results...');
        try {
          final summary = await _parseSurefireReports(projectPath);
          onLog?.call('INFO: Test results parsed successfully.');
          return summary;
        } catch (e) {
          onLog?.call('ERROR: Failed to parse Surefire reports: $e');
          // Return a summary indicating the error
          return TestExecutionSummary.initial(projectName)
              .copyWith(TestExecutionSummary(
                  projectName: projectName,
                  totalTests: 0,
                  time: 0,
                  executionDate: DateTime.now(),
                  errors: 1 // Indicate a parsing error
              ));
        }
      } else {
        onLog?.call('ERROR: Build failed with exit code: $exitCode');
        throw Exception('Build failed with exit code: $exitCode');
      }
    } catch (e, stackTrace) {
      onLog?.call('ERROR: Failed to start or complete Maven process: $e');
      debugPrintStack(stackTrace: stackTrace);
      rethrow;
    }
  }

  /// Finds and parses all Maven Surefire XML report files.
  Future<TestExecutionSummary> _parseSurefireReports(String projectPath) async {
    final reportDir = Directory(p.join(projectPath, 'target', 'surefire-reports'));
    final projectName = p.basename(projectPath);

    if (!await reportDir.exists()) {
      debugPrint('Warning: Surefire reports directory not found at ${reportDir.path}');
      // Return an empty summary but indicate it's a success as the build passed
      return TestExecutionSummary.initial(projectName);
    }

    var summary = TestExecutionSummary.initial(projectName);
    final files = reportDir.listSync().where((item) =>
        item.path.endsWith('.xml') && p.basename(item.path).startsWith('TEST-'));

    if (files.isEmpty) {
      debugPrint('Warning: No Surefire XML report files found in ${reportDir.path}');
      return summary;
    }

    for (final file in files) {
      final content = await (file as File).readAsString();
      final document = XmlDocument.parse(content);
      final testsuite = document.findAllElements('testsuite').first;

      final testSummary = TestExecutionSummary(
        projectName: projectName,
        totalTests: int.parse(testsuite.getAttribute('tests') ?? '0'),
        passed: 0, // we will calculate this
        failed: int.parse(testsuite.getAttribute('failures') ?? '0'),
        errors: int.parse(testsuite.getAttribute('errors') ?? '0'),
        skipped: int.parse(testsuite.getAttribute('skipped') ?? '0'),
        time: double.parse(testsuite.getAttribute('time') ?? '0.0'),
        executionDate: summary.executionDate, // Use the initial date
      );

      final passedCount = testSummary.totalTests - (testSummary.failed + testSummary.errors + testSummary.skipped);

      summary = summary.copyWith(testSummary.copyWith(
        TestExecutionSummary(
          projectName: projectName,
          totalTests: testSummary.totalTests,
          passed: passedCount,
          failed: testSummary.failed,
          errors: testSummary.errors,
          skipped: testSummary.skipped,
          time: testSummary.time,
          executionDate: testSummary.executionDate,
        )
      ));
    }
    return summary;
  }
}
