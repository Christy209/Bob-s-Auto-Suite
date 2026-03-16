import 'package:flutter/material.dart';

class TestNgConsoleScreen extends StatefulWidget {
  final Stream<String> logStream;

  const TestNgConsoleScreen({super.key, required this.logStream});

  @override
  State<TestNgConsoleScreen> createState() => _TestNgConsoleScreenState();
}

class _TestNgConsoleScreenState extends State<TestNgConsoleScreen> {
  final List<String> logs = [];
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    widget.logStream.listen((line) {
      setState(() {
        logs.add(line);
      });

      // Auto scroll to bottom
      Future.delayed(const Duration(milliseconds: 50), () {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(
            _scrollController.position.maxScrollExtent,
          );
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Running TestNG")),
      body: Container(
        color: Colors.black,
        padding: const EdgeInsets.all(10),
        child: logs.isEmpty
            ? const Text(
                "Waiting for TestNG output...",
                style: TextStyle(color: Colors.white),
              )
            : ListView.builder(
                controller: _scrollController,
                itemCount: logs.length,
                itemBuilder: (context, index) {
                  final line = logs[index];

                  return Text(
                    line,
                    style: TextStyle(
                      color: line.contains('ERROR')
                          ? Colors.redAccent
                          : Colors.greenAccent,
                      fontFamily: 'Consolas',
                      fontSize: 13,
                    ),
                  );
                },
              ),
      ),
    );
  }
}
