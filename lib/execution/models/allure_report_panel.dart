import 'package:flutter/material.dart';
import '../models/allure_models.dart';
import '../services/allure_service.dart';

class AllureReportPanel extends StatefulWidget {
  final String projectPath;

  const AllureReportPanel({super.key, required this.projectPath});

  @override
  State<AllureReportPanel> createState() => _AllureReportPanelState();
}

class _AllureReportPanelState extends State<AllureReportPanel> {
  List<AllureTestResult> _results = [];
  AllureTestResult? _selectedResult;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void didUpdateWidget(covariant AllureReportPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectPath != widget.projectPath) {
      _loadData();
    }
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    final data = await AllureService.loadResults(widget.projectPath);
    // Sort: Failed first, then by name
    data.sort((a, b) {
      if (a.status == 'failed' && b.status != 'failed') return -1;
      if (a.status != 'failed' && b.status == 'failed') return 1;
      return a.name.compareTo(b.name);
    });
    if (mounted) {
      setState(() {
        _results = data;
        _isLoading = false;
        if (_results.isNotEmpty) _selectedResult = _results.first;
      });
    }
  }

  Color _getStatusColor(String status) {
    switch (status.toLowerCase()) {
      case 'passed':
        return Colors.green;
      case 'failed':
        return Colors.redAccent;
      case 'broken':
        return Colors.orange;
      case 'skipped':
        return Colors.grey;
      default:
        return Colors.blue;
    }
  }

  IconData _getStatusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'passed':
        return Icons.check_circle;
      case 'failed':
        return Icons.cancel;
      case 'broken':
        return Icons.warning;
      case 'skipped':
        return Icons.remove_circle_outline;
      default:
        return Icons.help_outline;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    if (_results.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              "No Allure results found.",
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 8),
            ElevatedButton.icon(
              onPressed: _loadData,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text("Refresh"),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        // List of Tests
        SizedBox(
          width: 300,
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                color: const Color(0xFF252526),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Tests (${_results.length})",
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.refresh, size: 16),
                      onPressed: _loadData,
                      tooltip: "Reload Results",
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: _results.length,
                  itemBuilder: (context, index) {
                    final result = _results[index];
                    final isSelected = result == _selectedResult;
                    return ListTile(
                      dense: true,
                      selected: isSelected,
                      selectedTileColor: const Color(0xFF37373D),
                      leading: Icon(
                        _getStatusIcon(result.status),
                        color: _getStatusColor(result.status),
                        size: 16,
                      ),
                      title: Text(result.name, overflow: TextOverflow.ellipsis),
                      subtitle: Text(
                        "${result.duration.inMilliseconds}ms",
                        style: const TextStyle(fontSize: 10),
                      ),
                      onTap: () => setState(() => _selectedResult = result),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
        const VerticalDivider(width: 1, color: Colors.black),
        // Details Panel
        Expanded(
          child: _selectedResult == null
              ? const Center(child: Text("Select a test"))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedResult!.fullName,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _selectedResult!.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (_selectedResult!.statusDetails != null) ...[
                        const Text(
                          "Message:",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.redAccent,
                          ),
                        ),
                        SelectableText(_selectedResult!.statusDetails!.message),
                        const SizedBox(height: 16),
                        const Text(
                          "Stack Trace:",
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.black26,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: SelectableText(
                            _selectedResult!.statusDetails!.trace,
                            style: const TextStyle(
                              fontFamily: 'Consolas',
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ] else
                        const Text(
                          "No error details available.",
                          style: TextStyle(color: Colors.grey),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
