import 'package:flutter/material.dart';

class SelectTestsDialog extends StatefulWidget {
  final List<String> allTests;

  const SelectTestsDialog({super.key, required this.allTests});

  @override
  State<SelectTestsDialog> createState() => _SelectTestsDialogState();
}

class _SelectTestsDialogState extends State<SelectTestsDialog> {
  final Set<String> _selectedTests = {};

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Select Test Cases to Run'),
      content: SizedBox(
        width: 600, // A good width for displaying class names
        height: 400,
        child: widget.allTests.isEmpty
            ? const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.search_off, size: 48, color: Colors.grey),
                    SizedBox(height: 16),
                    Text('No TestNG test classes found in src/test/java.'),
                  ],
                ),
              )
            : Scrollbar(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: widget.allTests.length,
                  itemBuilder: (context, index) {
                    final testClass = widget.allTests[index];
                    final isSelected = _selectedTests.contains(testClass);
                    return CheckboxListTile(
                      title: Text(testClass),
                      value: isSelected,
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (bool? value) {
                        setState(() {
                          if (value == true) {
                            _selectedTests.add(testClass);
                          } else {
                            _selectedTests.remove(testClass);
                          }
                        });
                      },
                    );
                  },
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton.icon(
          icon: const Icon(Icons.play_arrow),
          label: const Text('Run Selected'),
          onPressed: _selectedTests.isEmpty
              ? null
              : () {
                  // Return the selected tests as a list
                  Navigator.pop(context, _selectedTests.toList());
                },
        ),
      ],
    );
  }
}
