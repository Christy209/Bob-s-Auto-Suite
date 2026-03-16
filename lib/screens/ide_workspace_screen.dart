import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import '../projects/project_explorer.dart';
import '../editor/code_editor.dart';
import '../services/workspace_service.dart';
import '../shared/theme/app_theme.dart';
import '../execution/ui/allure_report_panel.dart';

class EditorTab {
  final String title;
  final File? file;
  final String? content;
  EditorTab.file(this.file) : title = p.basename(file!.path), content = null;
  EditorTab.virtual(this.title, this.content) : file = null;
}

class IdeWorkspaceScreen extends StatefulWidget {
  const IdeWorkspaceScreen({super.key});

  @override
  State<IdeWorkspaceScreen> createState() => _IdeWorkspaceScreenState();
}

class _IdeWorkspaceScreenState extends State<IdeWorkspaceScreen> {
  final List<EditorTab> _openFiles = [];
  int _activeFileIndex = -1;
  bool _showBottomPanel = false;
  String _activeProject = '';

  @override
  void initState() {
    super.initState();
    // Ensure projects are loaded
    WorkspaceService.loadProjects();
  }

  void _openItem(dynamic item) {
    EditorTab tab;
    if (item is File) {
      tab = EditorTab.file(item);
      // Determine active project based on file path
      for (var proj in WorkspaceService.projects) {
        if (item.path.startsWith(proj.path)) {
          _activeProject = proj.path;
        }
      }
    } else if (item is Map<String, String>) {
      tab = EditorTab.virtual(item['title']!, item['content']);
    } else {
      return;
    }

    int existingIndex = _openFiles.indexWhere((t) => t.title == tab.title);
    setState(() {
      if (existingIndex != -1) {
        _activeFileIndex = existingIndex;
      } else {
        _openFiles.add(tab);
        _activeFileIndex = _openFiles.length - 1;
      }
    });
  }

  void _closeFile(int index) {
    setState(() {
      _openFiles.removeAt(index);
      if (_activeFileIndex >= _openFiles.length) {
        _activeFileIndex = _openFiles.length - 1;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    // Use the dark theme for the IDE look
    return Theme(
      data: AppTheme.darkTheme,
      child: Scaffold(
        body: Row(
          children: [
            // Left: Project Explorer
            SizedBox(
              width: 250,
              child: ProjectExplorer(
                projects: WorkspaceService.projects,
                onFileOpen: _openItem,
              ),
            ),
            const VerticalDivider(width: 1, color: Colors.black),
            // Center: Editor Area
            Expanded(
              child: Column(
                children: [
                  // Tab Bar
                  Container(
                    height: 35,
                    color: const Color(0xFF2D2D2D),
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: _openFiles.length,
                      itemBuilder: (context, index) {
                        final tab = _openFiles[index];
                        final isActive = index == _activeFileIndex;
                        return GestureDetector(
                          onTap: () => setState(() => _activeFileIndex = index),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            color: isActive
                                ? const Color(0xFF1E1E1E)
                                : Colors.transparent,
                            alignment: Alignment.center,
                            child: Row(
                              children: [
                                Text(
                                  tab.title,
                                  style: TextStyle(
                                    color: isActive
                                        ? Colors.white
                                        : Colors.grey,
                                    fontSize: 13,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () => _closeFile(index),
                                  child: const Icon(
                                    Icons.close,
                                    size: 14,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  // Editor Content
                  Expanded(
                    child: _activeFileIndex != -1
                        ? ExcludeSemantics(
                            // Workaround: Prevents 'viewId' accessibility errors on Windows
                            excluding: Platform.isWindows,
                            child: CodeEditor(
                              file: _openFiles[_activeFileIndex].file,
                              initialContent:
                                  _openFiles[_activeFileIndex].content,
                            ),
                          )
                        : const Center(child: Text("Select a file to edit")),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Divider(height: 1, color: Colors.black),
            if (_showBottomPanel)
              SizedBox(
                height: 250,
                child: _activeProject.isNotEmpty
                    ? AllureReportPanel(projectPath: _activeProject)
                    : const Center(
                        child: Text("Open a file to select active project"),
                      ),
              ),
            Container(
              height: 24,
              color: const Color(0xFF007ACC),
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () =>
                        setState(() => _showBottomPanel = !_showBottomPanel),
                    child: Row(
                      children: [
                        Icon(
                          _showBottomPanel
                              ? Icons.keyboard_arrow_down
                              : Icons.keyboard_arrow_up,
                          size: 14,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 4),
                        const Text(
                          "Test Results (Allure)",
                          style: TextStyle(color: Colors.white, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (_activeProject.isNotEmpty)
                    Text(
                      "Project: ${p.basename(_activeProject)}",
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
