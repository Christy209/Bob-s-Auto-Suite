import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import '../execution/models/execution_result.dart';
import '../services/workspace_service.dart';

class LiveConsoleScreen extends StatefulWidget {
  final Stream<String> logStream;
  final String projectPath;
  final void Function(ExecutionResult) onExecutionComplete;

  const LiveConsoleScreen({
    super.key,
    required this.logStream,
    required this.projectPath,
    required this.onExecutionComplete,
  });

  @override
  State<LiveConsoleScreen> createState() => _LiveConsoleScreenState();
}

class _LiveConsoleScreenState extends State<LiveConsoleScreen> {
  late ScrollController _scrollController;
  final List<String> consoleLogs = [];
  String status = 'RUNNING';
  Color statusColor = Colors.orange;
  StreamSubscription<String>? _subscription;
  ExecutionResult? executionResult;
  bool isExecuting = true;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    _listenToStream();
  }

  void _listenToStream() {
    _subscription = widget.logStream.listen(
      (String log) {
        if (!mounted) return;
        setState(() => consoleLogs.add(log));

        // Auto-scroll to bottom
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.animateTo(
              _scrollController.position.maxScrollExtent,
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeOut,
            );
          }
        });

        // Check for completion
        if (log.contains('BUILD SUCCESS') || log.contains('BUILD FAILURE')) {
          _onExecutionComplete();
        }
      },
      onDone: () {
        if (!mounted) return;
        _onExecutionComplete();
      },
      onError: (error) {
        if (!mounted) return;
        setState(() {
          consoleLogs.add('[ERROR] $error');
          status = 'ERROR';
          statusColor = Colors.red;
          isExecuting = false;
        });
      },
    );
  }

  void _onExecutionComplete() {
    if (!mounted) return;

    // Parse results from logs
    int passed = 0;
    int failed = 0;
    int skipped = 0;
    int total = 0;

    // 1. Try parsing Maven summary
    final summaryRegex = RegExp(
      r'Tests run:\s*(\d+),\s*Failures:\s*(\d+),\s*Errors:\s*(\d+),\s*Skipped:\s*(\d+)',
    );
    bool foundSummary = false;

    for (final log in consoleLogs.reversed) {
      final match = summaryRegex.firstMatch(log);
      if (match != null) {
        final run = int.parse(match.group(1)!);
        final failures = int.parse(match.group(2)!);
        final errors = int.parse(match.group(3)!);
        final skips = int.parse(match.group(4)!);

        total = run;
        failed = failures + errors;
        skipped = skips;
        passed = total - failed - skipped;
        foundSummary = true;
        break;
      }
    }

    if (!foundSummary) {
      for (final log in consoleLogs) {
        if (log.contains('[PASS]')) passed++;
        if (log.contains('[FAIL]')) failed++;
        if (log.contains('[SKIP]')) skipped++;
      }
      total = passed + failed + skipped;
    }

    // Determine status
    final hasFailure = consoleLogs.any(
      (log) => log.contains('BUILD FAILURE') || log.contains('[FAIL]'),
    );
    final hasError = consoleLogs.any((log) => log.contains('[ERROR]'));

    setState(() {
      isExecuting = false;
      if (hasFailure || hasError) {
        status = 'FAILED';
        statusColor = Colors.red;
      } else {
        status = 'SUCCESS';
        statusColor = Colors.green;
      }
    });

    // 2. Try to load from XML for better accuracy
    final xmlFile = File(
      '${widget.projectPath}/target/surefire-reports/testng-results.xml',
    );

    if (xmlFile.existsSync()) {
      WorkspaceService.reloadProjectExecutionsFromXml(widget.projectPath);
      executionResult = WorkspaceService.getLastExecutionForProject(
        widget.projectPath,
      );
    }

    // 3. Fallback to log-based result
    if (executionResult == null) {
      executionResult = ExecutionResult(
        projectPath: widget.projectPath,
        totalTests: total,
        passed: passed,
        failed: failed,
        skipped: skipped,
        duration: consoleLogs.length * 100.0,
        testResults: [],
      );
      // Save to workspace
      WorkspaceService.addExecution(widget.projectPath, executionResult!);
    }

    WorkspaceService.lastExecution.value = executionResult;
  }

  @override
  void dispose() {
    _subscription?.cancel(); // ✅ CANCEL STREAM
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            const Text('Execution Console'),
            const SizedBox(width: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.2),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                status,
                style: TextStyle(
                  color: statusColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const Spacer(),
            if (!isExecuting)
              ElevatedButton.icon(
                onPressed: () {
                  widget.onExecutionComplete(executionResult!);
                },
                icon: const Icon(Icons.check),
                label: const Text('View Results'),
              ),
          ],
        ),
        backgroundColor: Colors.grey.shade900,
      ),
      body: ListView.builder(
        controller: _scrollController,
        padding: const EdgeInsets.all(16),
        itemCount: consoleLogs.length,
        itemBuilder: (_, index) {
          final log = consoleLogs[index];
          Color color = Colors.grey.shade400;
          if (log.contains('[INFO]')) color = Colors.green;
          if (log.contains('[PASS]')) color = Colors.greenAccent;
          if (log.contains('[FAIL]') || log.contains('[ERROR]')) {
            color = Colors.red;
          }
          if (log.contains('[SKIP]')) color = Colors.orange;

          return Text(
            log,
            style: TextStyle(color: color, fontFamily: 'Courier', fontSize: 12),
          );
        },
      ),
    );
  }
}
