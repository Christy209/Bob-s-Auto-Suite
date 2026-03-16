import 'package:flutter/material.dart';
import '../models/test_case.dart';

class RunTestcaseScreen extends StatefulWidget {
  final List<TestCase> testCases;

  const RunTestcaseScreen({super.key, required this.testCases});

  @override
  State<RunTestcaseScreen> createState() => _RunTestcaseScreenState();
}

class _RunTestcaseScreenState extends State<RunTestcaseScreen> {
  bool selectAll = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Run Testcases')),
      body: Column(
        children: [
          // ✅ SELECT ALL
          CheckboxListTile(
            title: const Text('ALL'),
            value: selectAll,
            onChanged: (value) {
              setState(() {
                selectAll = value!;
                for (var tc in widget.testCases) {
                  tc.selected = selectAll;
                }
              });
            },
          ),

          const Divider(),

          // ✅ TEST CASE LIST (LIKE JENKINS)
          Expanded(
            child: ListView.builder(
              itemCount: widget.testCases.length,
              itemBuilder: (context, index) {
                final tc = widget.testCases[index];

                return CheckboxListTile(
                  title: Text(tc.name),
                  subtitle: Text(tc.status),
                  value: tc.selected,
                  onChanged: (value) {
                    setState(() {
                      tc.selected = value!;
                      selectAll = widget.testCases.every((e) => e.selected);
                    });
                  },
                );
              },
            ),
          ),

          // ✅ RUN BUTTON
          Padding(
            padding: const EdgeInsets.all(12),
            child: ElevatedButton.icon(
              icon: const Icon(Icons.play_arrow),
              label: const Text('Build'),
              onPressed: () {
                final selectedTests = widget.testCases
                    .where((t) => t.selected)
                    .toList();

                debugPrint('RUNNING: ${selectedTests.map((e) => e.name)}');
              },
            ),
          ),
        ],
      ),
    );
  }
}
