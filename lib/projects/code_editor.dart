import 'dart:io';
import 'package:flutter/material.dart';

class CodeEditor extends StatefulWidget {
  final File? file;

  const CodeEditor({super.key, this.file});

  @override
  State<CodeEditor> createState() => _CodeEditorState();
}

class _CodeEditorState extends State<CodeEditor> {
  final TextEditingController _controller = TextEditingController();
  String? _content;

  @override
  void didUpdateWidget(covariant CodeEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.file != oldWidget.file) {
      _loadFile();
    }
  }

  @override
  void initState() {
    super.initState();
    _loadFile();
  }

  Future<void> _loadFile() async {
    if (widget.file == null) {
      _controller.text = '';
      return;
    }
    try {
      final content = await widget.file!.readAsString();
      setState(() {
        _content = content;
        _controller.text = content;
      });
    } catch (e) {
      _controller.text = 'Error reading file: $e';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.file == null) {
      return const Center(
        child: Text('No file selected', style: TextStyle(color: Colors.grey)),
      );
    }

    return Container(
      color: const Color(0xFF1E1E1E),
      child: TextField(
        controller: _controller,
        maxLines: null,
        style: const TextStyle(fontFamily: 'Consolas', color: Colors.white),
        decoration: const InputDecoration(
          border: InputBorder.none,
          contentPadding: EdgeInsets.all(16),
        ),
      ),
    );
  }
}
