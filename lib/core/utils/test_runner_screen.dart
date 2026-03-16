import 'package:flutter/material.dart';

class TestRunnerScreen extends StatefulWidget {
  const TestRunnerScreen({super.key});

  @override
  State<TestRunnerScreen> createState() => _TestRunnerScreenState();
}

class _TestRunnerScreenState extends State<TestRunnerScreen> {
  // --- STATE MANAGEMENT ---
  // Example test names for demonstration
  final List<String> _availableTests = [
    'TestCases.ExampleTest1',
    'TestCases.ExampleTest2',
    'TestCases.ExampleTest3',
    'TestCases.ExampleTest4',
    'TestCases.ExampleTest5',
    'TestCases.ExampleTest6',
  ];

  // Holds the tests selected from Available Tests
  final List<String> _selectedTests = [];

  // Holds the tests added to the Execution Queue
  final List<String> _executionQueue = [];

  /// Adds a test from the Available list to the Selected list
  void _selectTest(String testName) {
    setState(() {
      if (!_selectedTests.contains(testName)) {
        _selectedTests.add(testName);
        print("Selected: $testName"); // Debug print
      }
    });
  }

  /// Adds a test from the Selected list to the Execution Queue
  void _addToExecutionQueue(String testName) {
    setState(() {
      if (!_executionQueue.contains(testName)) {
        _executionQueue.add(testName);
        print("Added to Queue: $testName"); // Debug print
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '${testName.replaceFirst("TestCases.", "")} added to Execution Queue',
            ),
            duration: const Duration(seconds: 1),
          ),
        );
      }
    });
  }

  /// Removes a test from the Execution Queue
  void _removeFromQueue(String testName) {
    setState(() {
      _executionQueue.remove(testName);
      print("Removed from Queue: $testName"); // Debug print
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Bob's AutoSuite - Test Case Runner"),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Left Panel: Available Test Cases
          Expanded(
            child: _buildTestCasePanel(
              title: 'Available TestCases',
              testCases: _availableTests,
              onItemTap: _selectTest,
              itemIcon: Icons.add_circle_outline,
              iconColor: Colors.blue,
            ),
          ),
          const VerticalDivider(width: 1),

          // Middle Panel: Selected Test Cases
          Expanded(
            child: _buildTestCasePanel(
              title: 'Selected TestCases',
              testCases: _selectedTests,
              onItemTap:
                  _addToExecutionQueue, // Click to add to execution queue
              itemIcon: Icons.play_circle_outline,
              iconColor: Colors.green,
            ),
          ),
          const VerticalDivider(width: 1),

          // Right Panel: Execution Queue
          Expanded(child: _buildExecutionQueuePanel()),
        ],
      ),
    );
  }

  /// A reusable widget for Available and Selected panels
  Widget _buildTestCasePanel({
    required String title,
    required List<String> testCases,
    required void Function(String) onItemTap,
    required IconData itemIcon,
    required Color iconColor,
  }) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Text(title, style: Theme.of(context).textTheme.titleMedium),
        ),
        const Divider(height: 1),
        Expanded(
          child: testCases.isEmpty
              ? const Center(
                  child: Text(
                    'No tests available',
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  itemCount: testCases.length,
                  itemBuilder: (context, index) {
                    final testName = testCases[index];
                    return ListTile(
                      leading: Icon(itemIcon, color: iconColor),
                      title: Text(
                        testName.replaceFirst(
                          'TestCases.',
                          '',
                        ), // Show simple name
                        style: const TextStyle(fontSize: 14),
                      ),
                      onTap: () => onItemTap(testName),
                    );
                  },
                ),
        ),
      ],
    );
  }

  /// The right-side Execution Queue panel
  Widget _buildExecutionQueuePanel() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12.0),
          child: Text(
            'Execution Queue',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: _executionQueue.isEmpty
              ? const Center(
                  child: Text(
                    'Click a test from the "Selected" list to add it here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
                )
              : ListView.builder(
                  itemCount: _executionQueue.length,
                  itemBuilder: (context, index) {
                    final testName = _executionQueue[index];
                    return ListTile(
                      key: ValueKey(testName),
                      leading: Text('${index + 1}.'),
                      title: Text(testName.replaceFirst('TestCases.', '')),
                      trailing: IconButton(
                        icon: const Icon(
                          Icons.remove_circle_outline,
                          color: Colors.red,
                        ),
                        onPressed: () => _removeFromQueue(testName),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
