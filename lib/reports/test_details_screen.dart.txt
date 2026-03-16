import 'package:flutter/material.dart';
import '../execution/models/execution_result.dart';

class TestDetailsScreen extends StatelessWidget {
  final TestResult test;

  const TestDetailsScreen({super.key, required this.test});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(test.name)),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          child: Text(
            test.error ?? "No errors. Test executed successfully.",
            style: const TextStyle(
              fontFamily: 'monospace',
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}
