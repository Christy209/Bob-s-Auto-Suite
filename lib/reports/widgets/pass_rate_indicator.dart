import 'package:flutter/material.dart';
import '../../execution/models/execution_result.dart';

class PassRateIndicator extends StatelessWidget {
  final ExecutionResult result;

  const PassRateIndicator({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final passPercent = result.totalTests == 0
        ? 0.0
        : result.passed / result.totalTests;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Pass Rate",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 10),
        LinearProgressIndicator(
          value: passPercent,
          minHeight: 12,
          backgroundColor: Colors.grey.shade300,
          color: passPercent == 1.0
              ? Colors.green
              : (result.failed > 0 ? Colors.red : Colors.orange),
        ),
        const SizedBox(height: 6),
        Text(
          "${(passPercent * 100).toStringAsFixed(1)}%",
          style: const TextStyle(fontSize: 16),
        ),
      ],
    );
  }
}
