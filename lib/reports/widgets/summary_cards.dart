import 'package:flutter/material.dart';
import '../../execution/models/execution_result.dart';

class SummaryCards extends StatelessWidget {
  final ExecutionResult result;

  const SummaryCards({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _summaryCard("TOTAL", result.totalTests, Colors.blue),
        _summaryCard("PASSED", result.passed, Colors.green),
        _summaryCard("FAILED", result.failed, Colors.red),
        _summaryCard("SKIPPED", result.skipped, Colors.orange),
      ],
    );
  }

  Widget _summaryCard(String title, int value, Color color) {
    return Expanded(
      child: Card(
        color: color,
        margin: const EdgeInsets.symmetric(horizontal: 6),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              Text(title, style: const TextStyle(color: Colors.white)),
              const SizedBox(height: 8),
              Text(
                value.toString(),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
