import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../execution/models/execution_result.dart';
import '../services/maven_runner.dart';
import '../services/debugger_service.dart';
import '../services/workspace_service.dart';
import '../reports/reports_screen.dart';

class LiveExecutionScreen extends StatefulWidget {
  final Stream<String>? logStream;
  final String projectPath;
  final Function(ExecutionResult)? onExecutionComplete;
  final bool isHistoricalView;

  const LiveExecutionScreen({
    super.key,
    this.logStream,
    required this.projectPath,
    this.onExecutionComplete,
    this.isHistoricalView = false,
  }) : assert(isHistoricalView || logStream != null);

  @override
  State<LiveExecutionScreen> createState() => _LiveExecutionScreenState();
}

class _LiveExecutionScreenState extends State<LiveExecutionScreen> {
  final ScrollController _logScrollController = ScrollController();
  final List<String> _logs = [];
  final List<LiveTestItem> _tests = [];
  StreamSubscription<String>? _subscription;
  late DebuggerService _debuggerService;
  DebuggerState _debuggerState = DebuggerState.disconnected;
  bool _isDebugging = false;

  int _passed = 0;
  int _failed = 0;
  int _skipped = 0;
  bool _isExecuting = true;
  String _status = 'Running';
  Color _statusColor = Colors.blue;

  @override
  void initState() {
    super.initState();

    _debuggerService = DebuggerService.instance;
    _debuggerService.state.addListener(_onDebuggerStateChanged);
    _debuggerState = _debuggerService.state.value;
    _isDebugging = _debuggerState != DebuggerState.disconnected;

    if (widget.isHistoricalView) {
      _isExecuting = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadPreviousLogs();
      });
    } else {
      // 1. Restore logs from the running execution if available
      final running = MavenRunner.currentExecution.value;
      if (running != null && running.projectPath == widget.projectPath) {
        // Load all previous logs
        _logs.addAll(running.logs);

        // Re-parse them to restore the test list and counters
        for (final line in running.logs) {
          if (line.startsWith('##STATUS:')) {
            final status = line.substring(9);
            if (status == 'SUCCESS') {
              _status = 'Success';
            } else if (status == 'FAILED')
              _status = 'Failed';
            else if (status == 'ABORTED')
              _status = 'Aborted';

            if (status == 'SUCCESS') {
              _statusColor = Colors.green;
            } else if (status == 'FAILED')
              _statusColor = Colors.red;
            else if (status == 'ABORTED')
              _statusColor = Colors.orange;
          } else {
            _parseLine(line);
          }
        }
      }

      _subscription = widget.logStream!.listen(
        (line) {
          if (!mounted) return;
          // Guard against processing events after completion is triggered
          if (!_isExecuting) return;

          final cleanLine = line.endsWith('\n')
              ? line.substring(0, line.length - 1)
              : line;

          if (cleanLine.startsWith('##STATUS:')) {
            final status = cleanLine.substring(9);
            _onExecutionComplete(status);
            return; // Don't add status lines to log
          }

          setState(() {
            _logs.add(cleanLine);
            _parseLine(cleanLine);
          });
          // Ensure we scroll to bottom on new logs
          _scrollToBottom();
        },
        onDone: () {
          if (_isExecuting) {
            // If no status message was received before closing
            _onExecutionComplete('UNKNOWN');
          }
        },
        onError: (e) {
          if (!mounted) return;
          setState(() {
            _logs.add("Error: $e");
          });
          if (_isExecuting) {
            _onExecutionComplete('FAILED');
          }
        },
      );

      // Initial scroll to bottom after frame build
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _debuggerService.state.removeListener(_onDebuggerStateChanged);
    _logScrollController.dispose();
    super.dispose();
  }

  void _onDebuggerStateChanged() {
    if (mounted) {
      setState(() {
        _debuggerState = _debuggerService.state.value;
        _isDebugging = _debuggerState != DebuggerState.disconnected;

        // Also update the main status text based on debugger state if debugging
        if (_isDebugging && _isExecuting) {
          switch (_debuggerState) {
            case DebuggerState.running:
              _status = 'Running (Debug)';
              _statusColor = Colors.blue;
              break;
            case DebuggerState.paused:
              _status = 'Paused';
              _statusColor = Colors.orange;
              break;
            case DebuggerState.disconnected:
              // This will be handled by onExecutionComplete, but as a fallback:
              _status = 'Finished';
              _statusColor = Colors.grey;
              break;
          }
        }
      });
    }
  }

  void _onExecutionComplete(String finalStatus) {
    if (!_isExecuting) return; // Already handled

    // Set executing flag to false immediately to prevent processing stray events
    _isExecuting = false;

    if (mounted) {
      setState(() {
        switch (finalStatus) {
          case 'SUCCESS':
            _status = 'Success';
            _statusColor = Colors.green;
            break;
          case 'FAILED':
            _status = 'Failed';
            _statusColor = Colors.red;
            break;
          case 'ABORTED':
            _status = 'Aborted';
            _statusColor = Colors.orange;
            break;
          default:
            _status = 'Finished';
            _statusColor = Colors.grey;
        }
      });
    }

    // If the execution was aborted by the user, we should not attempt to parse
    // a potentially stale XML report or save a new execution result.
    // The "Aborted" status is temporary for the UI and doesn't represent a valid run.
    if (finalStatus == 'ABORTED') {
      return;
    }

    // Try to load from XML first for accuracy
    final bool reloadedFromXml =
        WorkspaceService.reloadProjectExecutionsFromXml(widget.projectPath);

    if (reloadedFromXml) {
      // Update UI with accurate test names from XML
      final result = WorkspaceService.getLastExecutionForProject(
        widget.projectPath,
      );
      if (result != null) {
        setState(() {
          _tests.clear();
          for (final t in result.testResults) {
            String status = 'Passed';
            final s = t.status.toLowerCase();
            if (s == 'failed' || s == 'fail') {
              status = 'Failed';
            } else if (s == 'skipped' || s == 'skip')
              status = 'Skipped';
            _tests.add(LiveTestItem(name: t.name, status: status));
          }
          _recalculateCounters();
        });
      }
    } else if (finalStatus != 'ABORTED') {
      // Fallback to log-based result if not aborted
      final testResults = _tests
          .map(
            (t) => TestResult(
              name: t.name,
              status: t.status.toLowerCase(),
              duration: 0, // Not tracked in live view
            ),
          )
          .toList();

      final result = ExecutionResult(
        projectPath: widget.projectPath,
        totalTests: _tests.length,
        passed: _passed,
        failed: _failed,
        skipped: _skipped,
        duration: 0,
        testResults: testResults,
      );
      WorkspaceService.addExecution(widget.projectPath, result);
    }

    // Call the widget's onExecutionComplete callback if it exists
    final finalResult = WorkspaceService.getLastExecutionForProject(
      widget.projectPath,
    );
    if (finalResult != null) {
      widget.onExecutionComplete?.call(finalResult);
    }
  }

  void _stopExecution() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Stop Execution'),
        content: const Text(
          'Are you sure you want to stop the running process?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              MavenRunner.stop();
            },
            child: const Text('Stop', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _viewReport() {
    final result = WorkspaceService.getLastExecutionForProject(
      widget.projectPath,
    );
    if (result != null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) => ReportsScreen(initialResult: result),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not find execution result to display.'),
        ),
      );
    }
  }

  void _loadPreviousLogs() {
    final prevLogs = WorkspaceService.getLogs(widget.projectPath);
    if (prevLogs.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('No previous logs found.')));
      return;
    }

    setState(() {
      _logs.clear();
      _logs.addAll(prevLogs);

      final lastResult = WorkspaceService.getLastExecutionForProject(
        widget.projectPath,
      );
      if (lastResult != null) {
        _tests.clear();
        for (final t in lastResult.testResults) {
          String status = 'Passed';
          final s = t.status.toLowerCase();
          if (s == 'failed' || s == 'fail') {
            status = 'Failed';
          } else if (s == 'skipped' || s == 'skip')
            status = 'Skipped';
          _tests.add(LiveTestItem(name: t.name, status: status));
        }
        _recalculateCounters();

        if (lastResult.failed > 0) {
          _status = 'Failed';
          _statusColor = Colors.red;
        } else {
          _status = 'Success';
          _statusColor = Colors.green;
        }
      }
    });
  }

  void _scrollToBottom() {
    if (_logScrollController.hasClients) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        _logScrollController.animateTo(
          _logScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
        );
      });
    }
  }

  void _copyAllLogs() {
    final all = _logs.join('\n');
    Clipboard.setData(ClipboardData(text: all));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Copied all console logs to clipboard')),
      );
    }
  }

  void _recalculateCounters() {
    _passed = _tests.where((t) => t.status == 'Passed').length;
    _failed = _tests.where((t) => t.status == 'Failed').length;
    _skipped = _tests.where((t) => t.status == 'Skipped').length;
  }

  void _parseLine(String line) {
    final trimmed = line.trim();

    if (trimmed.startsWith('PASSED:')) {
      // Custom log format
      final name = trimmed.substring(7).trim();
      _updateTestStatus(name, 'Passed');
    } else if (trimmed.startsWith('FAILED:')) {
      // Custom log format
      final name = trimmed.substring(7).trim();
      _updateTestStatus(name, 'Failed');
    } else if (trimmed.startsWith('SKIPPED:')) {
      // Custom log format
      final name = trimmed.substring(8).trim();
      _updateTestStatus(name, 'Skipped');
    }
    _recalculateCounters();
  }

  void _updateTestStatus(String name, String status) {
    final index = _tests.indexWhere((t) => t.name == name);
    if (index != -1) {
      _tests[index].status = status;
    } else {
      _tests.add(LiveTestItem(name: name, status: status));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          tooltip: 'Back to Dashboard',
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        title: Text(_isDebugging ? 'Debug' : 'Live Execution'),
        backgroundColor: const Color(0xFF252526),
        elevation: 0,
        actions: [
          if (_isExecuting && _isDebugging) ...[
            // Debugger controls
            IconButton(
              icon: const Icon(Icons.play_arrow, color: Colors.green),
              tooltip: "Resume (F8)",
              onPressed: _debuggerState == DebuggerState.paused
                  ? _debuggerService.resume
                  : null,
            ),
            IconButton(
              icon: const Icon(Icons.pause, color: Colors.orange),
              tooltip: "Suspend",
              onPressed: _debuggerState == DebuggerState.running
                  ? _debuggerService.suspend
                  : null,
            ),
            IconButton(
              icon: const Icon(Icons.stop, color: Colors.red),
              tooltip: "Terminate",
              onPressed: _debuggerService.terminate,
            ),
            const VerticalDivider(),
            IconButton(
              icon: const Icon(Icons.redo, color: Colors.blue), // Step Over
              tooltip: "Step Over (F6)",
              onPressed: _debuggerState == DebuggerState.paused
                  ? _debuggerService.stepOver
                  : null,
            ),
            IconButton(
              icon: const Icon(
                Icons.subdirectory_arrow_right,
                color: Colors.blue,
              ), // Step Into
              tooltip: "Step Into (F5)",
              onPressed: _debuggerState == DebuggerState.paused
                  ? _debuggerService.stepInto
                  : null,
            ),
            IconButton(
              icon: const Icon(
                Icons.keyboard_return,
                color: Colors.blue,
              ), // Step Return
              tooltip: "Step Return (F7)",
              onPressed: _debuggerState == DebuggerState.paused
                  ? _debuggerService.stepReturn
                  : null,
            ),
          ] else if (_isExecuting) ...[
            // Regular run controls
            IconButton(
              icon: const Icon(Icons.stop_circle_outlined, color: Colors.red),
              tooltip: "Stop Execution",
              onPressed: _stopExecution,
            ),
          ] else ...[
            // Post-execution controls
            TextButton.icon(
              onPressed: _viewReport,
              icon: const Icon(Icons.assessment, color: Colors.white),
              label: const Text(
                'View Report',
                style: TextStyle(color: Colors.white),
              ),
            ),
          ],
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            color: const Color(0xFF333333),
            child: Row(
              children: [
                Text(
                  "Status: ",
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _status,
                  style: TextStyle(
                    color: _statusColor,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                _statusBadge('Passed', _passed, Colors.green),
                const SizedBox(width: 16),
                _statusBadge('Failed', _failed, Colors.red),
                const SizedBox(width: 16),
                _statusBadge('Skipped', _skipped, Colors.orange),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  flex: 4,
                  child: Container(
                    color: const Color(0xFF1E1E1E),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          color: const Color(0xFF2D2D2D),
                          width: double.infinity,
                          child: const Text(
                            "Tests",
                            style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Expanded(
                          child: ListView.builder(
                            itemCount: _tests.length,
                            itemBuilder: (context, index) {
                              final test = _tests[index];
                              IconData icon;
                              Color color;
                              switch (test.status) {
                                case 'Passed':
                                  icon = Icons.check_circle;
                                  color = Colors.green;
                                  break;
                                case 'Failed':
                                  icon = Icons.cancel;
                                  color = Colors.red;
                                  break;
                                case 'Skipped':
                                  icon = Icons.remove_circle;
                                  color = Colors.orange;
                                  break;
                                case 'Running':
                                  icon = Icons.sync;
                                  color = Colors.blue;
                                  break;
                                default:
                                  icon = Icons.circle_outlined;
                                  color = Colors.grey;
                              }
                              return Container(
                                decoration: const BoxDecoration(
                                  border: Border(
                                    bottom: BorderSide(color: Colors.white10),
                                  ),
                                ),
                                child: ListTile(
                                  leading: test.status == 'Running'
                                      ? SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: color,
                                          ),
                                        )
                                      : Icon(icon, color: color, size: 18),
                                  title: Text(
                                    test.name,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13,
                                    ),
                                  ),
                                  trailing: Text(
                                    test.status,
                                    style: TextStyle(
                                      color: color,
                                      fontSize: 11,
                                    ),
                                  ),
                                  dense: true,
                                  visualDensity: VisualDensity.compact,
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 0,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const VerticalDivider(width: 1, color: Colors.black),
                Expanded(
                  flex: 6,
                  child: Container(
                    color: const Color(0xFF1E1E1E),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          color: const Color(0xFF2D2D2D),
                          width: double.infinity,
                          child: const Text(
                            "Console Output",
                            style: TextStyle(
                              color: Colors.white70,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Scrollbar(
                            controller: _logScrollController,
                            thumbVisibility: true,
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onSecondaryTapDown: (details) async {
                                final selected = await showMenu<String>(
                                  context: context,
                                  position: RelativeRect.fromRect(
                                    details.globalPosition & const Size(1, 1),
                                    Offset.zero &
                                        (Overlay.of(context).context.size ??
                                            Size.zero),
                                  ),
                                  items: [
                                    const PopupMenuItem(
                                      value: 'copy_all',
                                      child: Text('Copy All'),
                                    ),
                                  ],
                                );
                                if (selected == 'copy_all') {
                                  _copyAllLogs();
                                }
                              },
                              child: SingleChildScrollView(
                                controller: _logScrollController,
                                padding: const EdgeInsets.all(8),
                                child: SelectableText(
                                  _logs.join('\n'),
                                  style: const TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: 12,
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(String label, int count, Color color) {
    return Row(
      children: [
        Icon(Icons.circle, size: 10, color: color),
        const SizedBox(width: 6),
        Text(
          '$label: $count',
          style: TextStyle(
            color: color,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ],
    );
  }
}

class LiveTestItem {
  String name;
  String status;
  LiveTestItem({required this.name, required this.status});
}
