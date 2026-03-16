import 'dart:io';
import 'package:flutter/material.dart';
import '../services/workspace_service.dart';
import '../core/utils/file_system_utils.dart';

class TestCasesPage extends StatefulWidget {
  const TestCasesPage({super.key});

  @override
  State<TestCasesPage> createState() => _TestCasesPageState();
}

class _TestCasesPageState extends State<TestCasesPage> {
  List<String> _testCaseNames = []; // Master list of all test cases
  List<String> _filteredTestCaseNames = []; // List displayed in the UI
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'All';
  Map<String, String> _testCaseStatuses = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadTestCases();
    _searchController.addListener(_filterTestCases);
  }

  @override
  void dispose() {
    _searchController.removeListener(_filterTestCases);
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTestCases() async {
    final projects = await WorkspaceService.loadProjects();
    final List<String> allTests = [];

    for (final project in projects) {
      if (Directory(project.path).existsSync()) {
        final tests = await scanForTestCases(project.path);
        // scanForTestCases returns qualified names like "TestCases.LoginTest"
        // We want just the class name "LoginTest"
        for (var t in tests) {
          if (t.contains('.')) {
            allTests.add(t.split('.').last);
          } else {
            allTests.add(t);
          }
        }
      }
    }

    if (mounted) {
      setState(() {
        _testCaseNames = allTests;
        _calculateStatuses();
        _filteredTestCaseNames = allTests;
        _isLoading = false;
      });
    }
  }

  void _calculateStatuses() {
    _testCaseStatuses.clear();
    final lastExec = WorkspaceService.lastExecution.value;

    // Default all to 'No Run'
    for (var name in _testCaseNames) {
      _testCaseStatuses[name] = 'No Run';
    }

    if (lastExec != null) {
      for (var result in lastExec.testResults) {
        for (var tcName in _testCaseNames) {
          // Check if the result belongs to this test case class
          if (result.name.contains(tcName)) {
            final currentStatus = _testCaseStatuses[tcName];
            final resultStatus = result.status.toUpperCase();

            String newStatus = 'No Run';
            if (resultStatus == 'FAIL') newStatus = 'Failed';
            else if (resultStatus == 'SKIP') newStatus = 'Skipped';
            else if (resultStatus == 'PASS') newStatus = 'Passed';

            // Priority: Failed > Skipped > Passed > No Run
            if (currentStatus == 'Failed') continue;
            if (newStatus == 'Failed') {
              _testCaseStatuses[tcName] = 'Failed';
            } else if (newStatus == 'Skipped' && currentStatus != 'Failed') {
              _testCaseStatuses[tcName] = 'Skipped';
            } else if (newStatus == 'Passed' && currentStatus == 'No Run') {
              _testCaseStatuses[tcName] = 'Passed';
            }
          }
        }
      }
    }
  }

  void _filterTestCases() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _filteredTestCaseNames = _testCaseNames.where((name) {
        final matchesSearch = name.toLowerCase().contains(query);
        final status = _testCaseStatuses[name] ?? 'No Run';
        final matchesFilter =
            _selectedFilter == 'All' || status == _selectedFilter;
        return matchesSearch && matchesFilter;
      }).toList();
    });
  }

  Widget _buildFilterChip(String label, {Color? color}) {
    final isSelected = _selectedFilter == label;
    return FilterChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (bool selected) {
        setState(() {
          _selectedFilter = label;
          _filterTestCases();
        });
      },
      backgroundColor: Colors.white,
      selectedColor: (color ?? Colors.blue).withOpacity(0.2),
      checkmarkColor: color ?? Colors.blue,
      labelStyle: TextStyle(
        color: isSelected ? (color ?? Colors.blue) : Colors.black87,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isSelected ? (color ?? Colors.blue) : Colors.grey.shade300,
        ),
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'Passed': return Colors.green;
      case 'Failed': return Colors.red;
      case 'Skipped': return Colors.orange;
      default: return Colors.grey;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA), // Light background for contrast
      appBar: AppBar(
        title: const Text('Test Cases', style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 1,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Search test cases...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    ),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Row(
                    children: [
                      _buildFilterChip('All'),
                      const SizedBox(width: 8),
                      _buildFilterChip('Passed', color: Colors.green),
                      const SizedBox(width: 8),
                      _buildFilterChip('Failed', color: Colors.red),
                      const SizedBox(width: 8),
                      _buildFilterChip('Skipped', color: Colors.orange),
                    ],
                  ),
                ),
                Expanded(
                  child: _filteredTestCaseNames.isEmpty
                      ? Center(
                          child: Text(
                            _searchController.text.isEmpty
                                ? 'No test cases found in src/main/java/TestCases.'
                                : 'No test cases found for "${_searchController.text}".',
                            style: const TextStyle(color: Colors.grey),
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 8,
                          ),
                          itemCount: _filteredTestCaseNames.length,
                          itemBuilder: (context, index) {
                            final testCaseName = _filteredTestCaseNames[index];
                            final status =
                                _testCaseStatuses[testCaseName] ?? 'No Run';
                            return Container(
                              margin: const EdgeInsets.only(bottom: 12),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 16,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(16),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.biotech_outlined,
                                      color:
                                          Theme.of(context).primaryColorDark),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Text(
                                      testCaseName,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF333333),
                                      ),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: _getStatusColor(status)
                                          .withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      status,
                                      style: TextStyle(
                                        color: _getStatusColor(status),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}