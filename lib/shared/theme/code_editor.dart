import 'dart:async';
import 'dart:io';

import 'package:code_text_field/code_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_highlight/themes/vs2015.dart';
import 'package:highlight/languages/dart.dart';
import 'package:highlight/languages/java.dart';
import 'package:highlight/languages/xml.dart';
import 'package:highlight/languages/yaml.dart';

class CodeEditor extends StatefulWidget {
  final File? file;
  final String? initialContent;
  final String? language;

  const CodeEditor({super.key, this.file, this.initialContent, this.language});

  @override
  State<CodeEditor> createState() => _CodeEditorState();
}

class _CodeEditorState extends State<CodeEditor> {
  CodeController? _codeController;
  Timer? _debounceTimer;
  final FocusNode _focusNode = FocusNode();

  bool _isSearchVisible = false;
  final TextEditingController _searchController = TextEditingController();
  final List<int> _matchIndices = [];
  int _currentMatchIndex = -1;

  @override
  void initState() {
    super.initState();
    _loadFromFile();
  }

  @override
  void didUpdateWidget(covariant CodeEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.file != widget.file) {
      _loadFromFile();
    }
  }

  void _loadFromFile() {
    if (widget.initialContent != null) {
      // Load virtual content (e.g. stack trace)
      _codeController = CodeController(
        text: widget.initialContent!,
        language: java,
      ); // Defaulting to Java for stack traces
      return;
    }

    if (widget.file == null) {
      _codeController = CodeController(text: '', language: dart);
      return;
    }

    final content = widget.file!.readAsStringSync();
    // Simple extension check to pick language
    final path = widget.file!.path.toLowerCase();
    final lang = path.endsWith('.java')
        ? java
        : path.endsWith('.xml')
        ? xml
        : path.endsWith('.yaml')
        ? yaml
        : dart;

    _codeController = CodeController(text: content, language: lang);
  }

  void _onCodeChanged(String value) {
    if (_debounceTimer?.isActive ?? false) _debounceTimer!.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 800), () {
      if (widget.file != null) {
        widget.file!.writeAsString(value);
        // Optional: Show a small 'Saved' indicator or log
      }
    });
  }

  void _toggleSearch() {
    setState(() {
      _isSearchVisible = !_isSearchVisible;
      if (!_isSearchVisible) {
        _matchIndices.clear();
        _currentMatchIndex = -1;
        _focusNode.requestFocus();
      }
    });
  }

  void _performSearch(String query) {
    _matchIndices.clear();
    if (query.isEmpty || _codeController == null) {
      setState(() => _currentMatchIndex = -1);
      return;
    }

    final text = _codeController!.text.toLowerCase();
    final q = query.toLowerCase();
    int start = 0;
    while (true) {
      final index = text.indexOf(q, start);
      if (index == -1) break;
      _matchIndices.add(index);
      start = index + 1;
    }

    setState(() {
      if (_matchIndices.isNotEmpty) {
        _currentMatchIndex = 0;
        _scrollToMatch();
      } else {
        _currentMatchIndex = -1;
      }
    });
  }

  void _nextMatch() {
    if (_matchIndices.isEmpty) return;
    setState(() {
      _currentMatchIndex = (_currentMatchIndex + 1) % _matchIndices.length;
      _scrollToMatch();
    });
  }

  void _prevMatch() {
    if (_matchIndices.isEmpty) return;
    setState(() {
      _currentMatchIndex =
          (_currentMatchIndex - 1 + _matchIndices.length) %
          _matchIndices.length;
      _scrollToMatch();
    });
  }

  void _scrollToMatch() {
    final index = _matchIndices[_currentMatchIndex];
    final length = _searchController.text.length;
    _codeController!.selection = TextSelection(
      baseOffset: index,
      extentOffset: index + length,
    );
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.file == null && widget.initialContent == null) {
      return const Center(
        child: Text("No file selected", style: TextStyle(color: Colors.grey)),
      );
    }

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _toggleSearch,
      },
      child: CodeTheme(
        data: CodeThemeData(styles: vs2015),
        child: Stack(
          children: [
            SingleChildScrollView(
              child: CodeField(
                focusNode: _focusNode,
                controller: _codeController!,
                textStyle: const TextStyle(
                  fontFamily: 'Consolas',
                  fontSize: 14,
                ),
                onChanged: _onCodeChanged,
              ),
            ),
            if (_isSearchVisible)
              Positioned(
                top: 0,
                right: 20,
                child: Container(
                  width: 300,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF252526),
                    borderRadius: const BorderRadius.only(
                      bottomLeft: Radius.circular(8),
                      bottomRight: Radius.circular(8),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 4,
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          autofocus: true,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                          decoration: const InputDecoration(
                            hintText: 'Find',
                            hintStyle: TextStyle(color: Colors.grey),
                            border: InputBorder.none,
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 8,
                            ),
                          ),
                          onChanged: _performSearch,
                          onSubmitted: (_) => _nextMatch(),
                        ),
                      ),
                      if (_matchIndices.isNotEmpty)
                        Text(
                          '${_currentMatchIndex + 1}/${_matchIndices.length}',
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 12,
                          ),
                        ),
                      IconButton(
                        icon: const Icon(
                          Icons.keyboard_arrow_up,
                          size: 18,
                          color: Colors.white,
                        ),
                        onPressed: _prevMatch,
                        tooltip: 'Previous Match',
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.keyboard_arrow_down,
                          size: 18,
                          color: Colors.white,
                        ),
                        onPressed: _nextMatch,
                        tooltip: 'Next Match (Enter)',
                      ),
                      IconButton(
                        icon: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.white,
                        ),
                        onPressed: _toggleSearch,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
