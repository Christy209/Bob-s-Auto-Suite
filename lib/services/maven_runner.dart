import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';

class RunningExecution {
  final String projectPath;
  final Process process;
  final Stream<String> logStream;
  final List<String> logs = [];

  RunningExecution({
    required this.projectPath,
    required this.process,
    required this.logStream,
  }) {
    logStream.listen(logs.add);
  }
}

class MavenRunner {
  static final ValueNotifier<RunningExecution?> currentExecution =
      ValueNotifier(null);

  static bool _wasManuallyStopped = false;

  static void stop() {
    if (currentExecution.value != null) {
      _wasManuallyStopped = true;
      currentExecution.value!.process.kill();
    }
  }

  /// Runs Maven tests, supporting single or multiple test cases.
  ///
  /// When multiple [testCases] are provided and [parallel] is false,
  /// they are run sequentially in a single Maven process.
  static Stream<String> runMavenTestLive(
    String projectPath, {
    List<String>? testCases,
    String? suiteXmlFile,
    bool debug = false,
    bool headless = false,
    bool parallel = false,
    int threadCount = 1,
    String? browser,
  }) {
    final controller = StreamController<String>.broadcast();

    Future<void> run() async {
      final args = ['test'];
      _wasManuallyStopped = false; // Reset flag
      stop(); // Stop any previous execution

      // --- Configuration Arguments ---

      // 1. Set execution mode (headless or normal)
      args.add(
        headless ? '-DexecutionMode=headless' : '-DexecutionMode=normal',
      );
      args.add(
        headless ? '-DdriverManager=headless' : '-DdriverManager=project',
      );

      // 2. Set browser if provided
      if (browser != null) {
        args.add('-Dbrowser=$browser');
      }

      // 3. Handle single or multiple test cases OR suite file
      if (suiteXmlFile != null) {
        args.add('-Dsurefire.suiteXmlFiles=$suiteXmlFile');
      } else if (testCases != null && testCases.isNotEmpty) {
        final testArg = testCases.join(',');
        args.add('-Dtest=$testArg');
      }

      // 4. Handle parallel execution
      // This will only be triggered if the 'parallel' flag is explicitly true.
      // By default, Maven runs tests sequentially.
      if (parallel) {
        args.add('-Dparallel=classes'); // A common parallel configuration
        args.add('-DthreadCount=${threadCount > 1 ? threadCount : 2}');
      }

      controller.add('EXEC: mvn ${args.join(' ')}');

      try {
        final process = await Process.start(
          'mvn',
          args,
          workingDirectory: projectPath,
          runInShell: true,
        );

        final execution = RunningExecution(
          projectPath: projectPath,
          process: process,
          logStream: controller.stream,
        );
        currentExecution.value = execution;

        // Pipe stdout and stderr to the stream controller
        process.stdout
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen(controller.add);
        process.stderr
            .transform(utf8.decoder)
            .transform(const LineSplitter())
            .listen((line) => controller.add('ERROR: $line'));

        final exitCode = await process.exitCode;
        if (_wasManuallyStopped) {
          controller.add('##STATUS: ABORTED');
        } else {
          controller.add('##STATUS: ${exitCode == 0 ? 'SUCCESS' : 'FAILED'}');
        }
      } catch (e, s) {
        controller.addError('Failed to start Maven process: $e', s);
      } finally {
        currentExecution.value = null;
        await controller.close();
      }
    }

    run();
    return controller.stream;
  }

  static Stream<String> runTestNgXmlLive(
    String projectPath,
    String testNgXmlPath, {
    bool headless = false,
    bool parallel = false,
    int threadCount = 1,
    String? browser,
  }) {
    final args = ['-Dsurefire.suiteXmlFiles=$testNgXmlPath', 'test'];

    // Set execution mode
    args.add(headless ? '-DexecutionMode=headless' : '-DexecutionMode=normal');
    args.add(headless ? '-DdriverManager=headless' : '-DdriverManager=project');

    if (browser != null) {
      args.add('-Dbrowser=$browser');
    }

    if (parallel) {
      args.add('-Dparallel=classes');
      args.add('-DthreadCount=${threadCount > 1 ? threadCount : 2}');
    }

    return runMavenTestLive(
      projectPath,
      suiteXmlFile: testNgXmlPath,
      headless: headless,
      parallel: parallel,
      threadCount: threadCount,
      browser: browser,
    );
  }
}
