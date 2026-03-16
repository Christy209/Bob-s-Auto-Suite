import 'package:flutter/material.dart';
import 'dart:io';
import '../services/workspace_service.dart';
import '../execution/models/execution_session.dart'; // Import the new model

class ConsoleScreen extends StatefulWidget {
  final String title;
  final ExecutionSession session; // Use session instead of raw stream
  final String projectPath; // <-- Add projectPath

  const ConsoleScreen({
    super.key,
    required this.title,
    required this.session,
    required this.projectPath,
  });

  @override
  State<ConsoleScreen> createState() => _ConsoleScreenState();
}

class _ConsoleScreenState extends State<ConsoleScreen> {
  final List<String> _logs = [];
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    widget.session.logStream.listen(
      (line) {
        setState(() {
          _logs.add(line);
        });

        // auto-scroll like Jenkins
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollController.hasClients) {
            _scrollController.jumpTo(
              _scrollController.position.maxScrollExtent,
            );
          }
        });
      },
      onError: (e) {
        setState(() {
          _logs.add('ERROR: $e');
        });
      },
    );

    // Listen to status for completion message
    widget.session.statusStream.listen((status) {
      if (status != ExecutionStatus.running) {
        setState(() {
          _logs.add(
            '\n✔ Process finished with status: ${status.name.toUpperCase()}',
          );
        });
      }
    });
  }

  Color _colorForLine(String line) {
    final l = line.toLowerCase();

    if (l.contains('error') || l.contains('failed')) {
      return Colors.redAccent;
    }
    if (l.contains('warning')) {
      return Colors.orangeAccent;
    }
    if (l.contains('success') || l.contains('build success')) {
      return Colors.greenAccent;
    }
    return Colors.greenAccent;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(widget.title),
        backgroundColor: Colors.black,
        actions: [
          if (widget.session.status == ExecutionStatus.running)
            IconButton(
              icon: const Icon(Icons.stop, color: Colors.redAccent),
              tooltip: 'Stop Process',
              onPressed: () => widget.session.abort(),
            ),
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'View History',
            onPressed: _showHistory,
          ),
          IconButton(
            icon: const Icon(Icons.save_alt),
            tooltip: 'Save Report',
            onPressed: _saveReportToFile,
          ),
        ],
      ),
      backgroundColor: Colors.black,
      body: Scrollbar(
        controller: _scrollController,
        thumbVisibility: true,
        child: ListView.builder(
          controller: _scrollController,
          padding: const EdgeInsets.all(12),
          itemCount: _logs.length,
          itemBuilder: (context, index) {
            final line = _logs[index];
            return Text(
              line,
              style: TextStyle(
                color: _colorForLine(line),
                fontFamily: 'Consolas',
                fontSize: 13,
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _saveReportToFile() async {
    try {
      final testResultsDir = Directory('${widget.projectPath}/TestResults');
      if (!await testResultsDir.exists()) {
        await testResultsDir.create(recursive: true);
      }
      final timestamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '')
          .replaceAll('-', '')
          .replaceAll('.', '');
      final file = File('${testResultsDir.path}/report_$timestamp.txt');
      await file.writeAsString(_logs.join('\n'));
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Report saved to ${file.path}')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to save report: $e')));
      }
    }
  }

  void _showHistory() {
    final history = WorkspaceService.getExecutionsForProject(
      widget.projectPath,
    );

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF0A1D37), // Navy Blue
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Execution History',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (history.isNotEmpty)
                    TextButton.icon(
                      icon: const Icon(
                        Icons.delete_sweep,
                        color: Colors.redAccent,
                      ),
                      label: const Text(
                        'Clear',
                        style: TextStyle(color: Colors.redAccent),
                      ),
                      onPressed: () {
                        WorkspaceService.clearHistory(widget.projectPath);
                        Navigator.pop(context);
                        _showHistory(); // Re-open to show empty state
                      },
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Expanded(
                child: history.isEmpty
                    ? const Center(
                        child: Text(
                          'No history available.',
                          style: TextStyle(color: Colors.white70),
                        ),
                      )
                    : ListView.builder(
                        itemCount: history.length,
                        itemBuilder: (context, index) {
                          // Show newest first
                          final result = history[history.length - 1 - index];
                          DateTime? date;
                          try {
                            date = DateTime.parse(result.timestamp);
                          } catch (_) {}

                          final bool isSuccess = result.failed == 0;

                          return ListTile(
                            leading: Icon(
                              isSuccess ? Icons.check_circle : Icons.cancel,
                              color: isSuccess
                                  ? Colors.greenAccent
                                  : Colors.redAccent,
                              size: 28,
                            ),
                            title: Text(
                              date?.toLocal().toString().split('.')[0] ??
                                  result.timestamp,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              'Passed: ${result.passed} | Failed: ${result.failed} | Skipped: ${result.skipped}',
                              style: TextStyle(
                                color: Colors.grey.shade400,
                                fontSize: 12,
                              ),
                            ),
                            onTap: () {
                              Navigator.pop(context);
                              // Future: Load selected execution logs
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
