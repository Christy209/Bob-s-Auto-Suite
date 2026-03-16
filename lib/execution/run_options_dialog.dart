import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'dart:io';
import 'package:path/path.dart' as p;
import '../core/utils/file_system_utils.dart';

class RunOptions {
  final bool isHeadless;
  final bool isParallel;
  final String browser;
  final int parallelThreads;
  final List<String>? selectedTestCases; // Multiple test cases to run

  RunOptions({
    required this.isHeadless,
    required this.isParallel,
    required this.browser,
    required this.parallelThreads,
    this.selectedTestCases,
  });

  @override
  String toString() {
    String result = '';
    if (isHeadless) result += ' [Headless]';
    if (isParallel) result += ' [Parallel: $parallelThreads threads]';
    if (browser.isNotEmpty) result += ' [Browser: $browser]';
    if (selectedTestCases != null && selectedTestCases!.isNotEmpty) {
      result += ' [Tests: ${selectedTestCases!.length} selected]';
    }
    return result.trim();
  }
}

class RunOptionsDialog extends StatefulWidget {
  final String runType; // e.g., "TestNG Test", "Maven Test", "Run All"
  final String? projectPath; // Path to project for scanning test cases

  const RunOptionsDialog({super.key, required this.runType, this.projectPath});

  @override
  State<RunOptionsDialog> createState() => _RunOptionsDialogState();
}

class _RunOptionsDialogState extends State<RunOptionsDialog> {
  late bool _isHeadless;
  late bool _isParallel;
  int _parallelThreads = 4;
  String _selectedBrowser = 'edge';
  final List<String> _browsers = ['chrome', 'edge', 'firefox'];

  // Execution mode selection
  late String
  _executionMode; // 'headless', 'parallel', 'testng', 'select_testcase'

  // Test case selection
  List<String> _availableTestCases = [];
  final Set<String> _selectedTestCases = {}; // Multi-select support
  bool _isLoadingTests = false;

  // Helper methods for Select All / Deselect All
  void _selectAllTestCases() {
    setState(() {
      _selectedTestCases.addAll(_availableTestCases);
    });
    debugPrint('DEBUG: Selected all ${_availableTestCases.length} test cases');
  }

  void _deselectAllTestCases() {
    setState(() {
      _selectedTestCases.clear();
    });
    debugPrint('DEBUG: Deselected all test cases');
  }

  void _toggleTestCase(String testCase) {
    setState(() {
      if (_selectedTestCases.contains(testCase)) {
        _selectedTestCases.remove(testCase);
      } else {
        _selectedTestCases.add(testCase);
      }
    });
    debugPrint(
      'DEBUG: Toggle test case: $testCase, selected: ${_selectedTestCases.contains(testCase)}',
    );
  }

  @override
  void initState() {
    super.initState();
    // Determine execution mode from runType or default to headless
    if (widget.runType.contains('Parallel')) {
      _executionMode = 'parallel';
      _isParallel = true;
      _isHeadless = false;
    } else if (widget.runType.contains('TestNG')) {
      _executionMode = 'testng';
      _isHeadless = false;
      _isParallel = false;
    } else if (widget.runType.contains('Select Test')) {
      _executionMode = 'select_testcase';
      _isHeadless = false;
      _isParallel = false;
      // Load test cases when init with Select Test mode
      _loadTestCases();
    } else {
      _executionMode = 'headless';
      _isHeadless = true;
      _isParallel = false;
    }
    debugPrint(
      'DEBUG RunOptionsDialog.initState: runType=${widget.runType}, _executionMode=$_executionMode',
    );
  }

  // Load test cases from project's TestCases folder
  Future<void> _loadTestCases() async {
    if (widget.projectPath == null) return;

    setState(() {
      _isLoadingTests = true;
    });

    try {
      final testCases = await scanForTestCases(widget.projectPath!);
      setState(() {
        _availableTestCases = testCases;
        _isLoadingTests = false;
      });
      debugPrint(
        'DEBUG: Loaded ${testCases.length} test cases from ${widget.projectPath}',
      );
    } catch (e) {
      debugPrint('DEBUG: Error loading test cases: $e');
      setState(() {
        _isLoadingTests = false;
        _availableTestCases = [];
      });
    }
  }

  void _showBrowserSelectionDialog({String title = 'Select Browser'}) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Choose which browser to use:'),
            const SizedBox(height: 16),
            ..._browsers.map((browser) {
              final isSelected = _selectedBrowser == browser;
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4.0),
                child: ListTile(
                  title: Text(browser.toUpperCase()),
                  leading: Radio<String>(
                    value: browser,
                    groupValue: _selectedBrowser,
                    onChanged: (value) {
                      setState(() => _selectedBrowser = value ?? 'edge');
                      Navigator.pop(ctx);
                    },
                  ),
                  selected: isSelected,
                  tileColor: isSelected
                      ? Colors.blue.shade100
                      : Colors.transparent,
                ),
              );
            }),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Execution Mode'),
      contentPadding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
      content: SizedBox(
        width: 450,
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: 200,
              maxHeight: 700, // allows scrolling for large content
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Select Execution Mode:',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                RadioListTile<String>(
                  title: const Text('Headless'),
                  subtitle: const Text(
                    'Run tests without UI (faster, suitable for CI/CD)',
                  ),
                  value: 'headless',
                  groupValue: _executionMode,
                  onChanged: (value) {
                    setState(() {
                      _executionMode = value ?? 'headless';
                      _isHeadless = true;
                      _isParallel = false;
                    });
                  },
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
                RadioListTile<String>(
                  title: const Text('Parallel'),
                  subtitle: const Text(
                    'Run tests in parallel (each thread needs a browser instance)',
                  ),
                  value: 'parallel',
                  groupValue: _executionMode,
                  onChanged: (value) {
                    setState(() {
                      _executionMode = value ?? 'parallel';
                      _isParallel = true;
                      _isHeadless = false;
                    });
                  },
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
                RadioListTile<String>(
                  title: const Text('TestNG'),
                  subtitle: const Text('Run TestNG test suite'),
                  value: 'testng',
                  groupValue: _executionMode,
                  onChanged: (value) {
                    setState(() {
                      _executionMode = value ?? 'testng';
                      _isHeadless = false;
                      _isParallel = false;
                    });
                  },
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),
                RadioListTile<String>(
                  title: const Text('Select Test Cases'),
                  subtitle: const Text('Choose specific test cases to run'),
                  value: 'select_testcase',
                  groupValue: _executionMode,
                  onChanged: (value) {
                    setState(() {
                      _executionMode = value ?? 'select_testcase';
                      _isHeadless = false;
                      _isParallel = false;
                      if (value == 'select_testcase') {
                        _loadTestCases();
                      }
                    });
                  },
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                ),

                // Divider between Execution Mode and Test Cases
                if (_executionMode == 'select_testcase') ...[
                  const Divider(height: 24, thickness: 1),
                  const SizedBox(height: 8),
                  const SizedBox(height: 12),
                  // Select All / Deselect All buttons
                  if (_availableTestCases.isNotEmpty) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton.icon(
                          onPressed: _selectAllTestCases,
                          icon: const Icon(Icons.select_all, size: 18),
                          label: const Text('Select All'),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: _deselectAllTestCases,
                          icon: const Icon(Icons.deselect, size: 18),
                          label: const Text('Deselect All'),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                  ],
                  SizedBox(
                    height: 180, // bounded height
                    child: _isLoadingTests
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(20.0),
                              child: CircularProgressIndicator(),
                            ),
                          )
                        : _availableTestCases.isEmpty
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(20.0),
                              child: Text(
                                'No test cases found in src/main/java/TestCases',
                                style: TextStyle(color: Colors.grey),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : ListView.builder(
                            itemCount: _availableTestCases.length,
                            itemBuilder: (context, index) {
                              final testCase = _availableTestCases[index];
                              final displayName = testCase.contains('.')
                                  ? testCase.split('.').last
                                  : testCase;
                              final isSelected = _selectedTestCases.contains(
                                testCase,
                              );
                              return CheckboxListTile(
                                dense: true,
                                value: isSelected,
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 0,
                                ),
                                title: Text(
                                  displayName,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: isSelected
                                        ? FontWeight.bold : FontWeight.normal,
                                    color: isSelected ? Colors.black : Colors.black87,
                                  ),
                                ),
                                onChanged: (bool? value) {
                                  _toggleTestCase(testCase);
                                },
                              );
                            },
                          ),
                  ),
                  if (_selectedTestCases.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Selected: ${_selectedTestCases.length} test case(s)',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.green.shade700,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                ],

                // Browser selector (for headless/parallel)
                if (_executionMode == 'headless' ||
                    _executionMode == 'parallel') ...[
                  DropdownButtonFormField<String>(
                    initialValue: _selectedBrowser,
                    decoration: const InputDecoration(
                      labelText: 'Browser',
                      helperText: 'Select browser for test execution',
                      isDense: true,
                    ),
                    items: _browsers
                        .map(
                          (b) => DropdownMenuItem(
                            value: b,
                            child: Text(b.toUpperCase()),
                          ),
                        )
                        .toList(),
                    onChanged: (v) =>
                        setState(() => _selectedBrowser = v ?? 'edge'),
                  ),
                  const SizedBox(height: 16),
                ],

                // Parallel threads slider
                if (_executionMode == 'parallel') ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Parallel Threads: $_parallelThreads',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Slider(
                          value: _parallelThreads.toDouble(),
                          min: 1,
                          max: 16,
                          divisions: 15,
                          label: '$_parallelThreads',
                          onChanged: (value) {
                            setState(() => _parallelThreads = value.toInt());
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                const Text(
                  'Select your desired options and press Run to start.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
                const SizedBox(height: 24),

                // Info box - Enhanced styling
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey.shade300, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 16,
                            color: Colors.blueGrey,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Execution Info',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Colors.blueGrey,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        _buildExecutionInfo(),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.black87,
                          height: 1.5,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            // Validate that at least one test case is selected when in select_testcase mode
            if (_executionMode == 'select_testcase' &&
                _selectedTestCases.isEmpty) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Please select at least one test case'),
                  backgroundColor: Colors.orange,
                ),
              );
              return;
            }

            final options = RunOptions(
              isHeadless: _isHeadless,
              isParallel: _isParallel,
              browser: _selectedBrowser,
              parallelThreads: _parallelThreads,
              selectedTestCases: _executionMode == 'select_testcase'
                  ? _selectedTestCases.toList()
                  : null,
            );
            debugPrint(
              'DEBUG RunOptionsDialog.Run clicked: mode=$_executionMode, options=$options',
            );
            Navigator.of(context).pop(options);
          },
          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
          child: const Text('Run'),
        ),
      ],
    );
  }

  String _buildExecutionInfo() {
    if (!_isHeadless && !_isParallel) {
      return 'Running with default settings:\n• UI enabled\n• Sequential execution\n• Browser: Edge';
    }

    List<String> info = [];

    if (_isHeadless) {
      info.add('🔧 HEADLESS MODE');
      info.add(
        '• Browser: ${_selectedBrowser.toUpperCase()} (no window visible)',
      );
      info.add('• Tests run in background');
    }

    if (_isParallel) {
      info.add('⚡ PARALLEL EXECUTION');
      info.add('• $_parallelThreads browser threads running simultaneously');
      info.add('• Browser: ${_selectedBrowser.toUpperCase()} (one per thread)');
      info.add('• ⚠️ Tests may interfere if sharing data');
    }

    if (!_isHeadless && !_isParallel) {
      info.add('• UI displays browser during execution');
      info.add('• Tests run one after another');
    }

    return info.join('\n');
  }
}
