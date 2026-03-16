import 'dart:async';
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
  Timer? _refreshTimer;

  @override
  void initState() {
    super.initState();
    _loadData();
    // Auto-refresh every 5 seconds to check for new results
    _refreshTimer = Timer.periodic(
      const Duration(seconds: 5),
      (_) => _loadData(silent: true),
    );
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant AllureReportPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.projectPath != widget.projectPath) {
      _loadData();
    }
  }

  Future<void> _loadData({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);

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
        // Select first result if nothing selected and results exist
        if (_results.isNotEmpty && _selectedResult == null) {
          _selectedResult = _results.first;
        }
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

  Widget _buildSummaryChip(String label, int count, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.5)),
      ),
      child: Row(
        children: [
          Text(
            count.toString(),
            style: TextStyle(color: color, fontWeight: FontWeight.bold),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(color: color.withOpacity(0.9), fontSize: 12),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _results.isEmpty) {
      return const Center(child: CircularProgressIndicator(strokeWidth: 2));
    }

    int passed = _results.where((r) => r.status == 'passed').length;
    int failed = _results.where((r) => r.status == 'failed').length;
    int broken = _results.where((r) => r.status == 'broken').length;
    int skipped = _results.where((r) => r.status == 'skipped').length;

    return Column(
      children: [
        // Summary Header
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          color: const Color(0xFF2D2D2D),
          child: Row(
            children: [
              const Text(
                "Allure Results",
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(width: 16),
              _buildSummaryChip("Passed", passed, Colors.green),
              const SizedBox(width: 8),
              _buildSummaryChip("Failed", failed, Colors.redAccent),
              const SizedBox(width: 8),
              _buildSummaryChip("Broken", broken, Colors.orange),
              const SizedBox(width: 8),
              _buildSummaryChip("Skipped", skipped, Colors.grey),
              const Spacer(),
              IconButton(
                icon: const Icon(
                  Icons.refresh,
                  size: 18,
                  color: Colors.white70,
                ),
                onPressed: () => _loadData(),
                tooltip: "Refresh Results",
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: Colors.black),
        // Main Content
        Expanded(
          child: Row(
            children: [
              // List of Tests
              SizedBox(
                width: 300,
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
                      title: Text(
                        result.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13),
                      ),
                      subtitle: Text(
                        "${result.duration.inMilliseconds}ms",
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.grey,
                        ),
                      ),
                      onTap: () => setState(() => _selectedResult = result),
                    );
                  },
                ),
              ),
              const VerticalDivider(width: 1, color: Colors.black),
              // Details Panel
              Expanded(
                child: _selectedResult == null
                    ? const Center(
                        child: Text(
                          "Select a test to view details",
                          style: TextStyle(color: Colors.grey),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SelectableText(
                              _selectedResult!.name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            SelectableText(
                              _selectedResult!.fullName,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (_selectedResult!.statusDetails != null) ...[
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF3C1E1E),
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: Colors.redAccent.withOpacity(0.3),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      "Error Message:",
                                      style: TextStyle(
                                        color: Colors.redAccent,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    SelectableText(
                                      _selectedResult!.statusDetails!.message,
                                      style: const TextStyle(
                                        color: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                "Stack Trace:",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white70,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.black26,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: SelectableText(
                                  _selectedResult!.statusDetails!.trace,
                                  style: const TextStyle(
                                    fontFamily: 'Consolas',
                                    fontSize: 12,
                                    color: Color(0xFFD4D4D4),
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
          ),
        ),
      ],
    );
  }
}
