import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'project_test_results.dart';

class ProjectExplorer extends StatefulWidget {
  final List<String> projects; // List of root paths
  final Function(dynamic) onFileOpen; // Accepts File or VirtualTab

  const ProjectExplorer({
    super.key,
    required this.projects,
    required this.onFileOpen,
  });

  @override
  State<ProjectExplorer> createState() => _ProjectExplorerState();
}

class _ProjectExplorerState extends State<ProjectExplorer> {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF252526), // VS Code Sidebar Color
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.all(10.0),
            child: Text(
              "EXPLORER",
              style: TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: widget.projects.length,
              itemBuilder: (context, index) {
                final projectPath = widget.projects[index];
                return _FileTreeItem(
                  entity: Directory(projectPath),
                  onFileOpen: widget.onFileOpen,
                  onOpenStackTrace: (title, content) =>
                      widget.onFileOpen({'title': title, 'content': content}),
                  isRoot: true,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FileTreeItem extends StatefulWidget {
  final FileSystemEntity entity;
  final Function(dynamic) onFileOpen;
  final Function(String, String)? onOpenStackTrace;
  final bool isRoot;

  const _FileTreeItem({
    required this.entity,
    required this.onFileOpen,
    this.onOpenStackTrace,
    this.isRoot = false,
  });

  @override
  State<_FileTreeItem> createState() => _FileTreeItemState();
}

class _FileTreeItemState extends State<_FileTreeItem> {
  bool _isExpanded = false;
  List<FileSystemEntity> _children = [];

  @override
  void initState() {
    super.initState();
    if (widget.isRoot) _isExpanded = true;
    if (_isExpanded) _loadChildren();
  }

  Future<void> _loadChildren() async {
    if (widget.entity is Directory) {
      final dir = widget.entity as Directory;
      try {
        final List<FileSystemEntity> entities = await dir.list().toList();
        // Sort: Folders first, then files
        entities.sort((a, b) {
          if (a is Directory && b is File) return -1;
          if (a is File && b is Directory) return 1;
          return p.basename(a.path).compareTo(p.basename(b.path));
        });
        if (mounted) {
          setState(() {
            _children = entities;
          });
        }
      } catch (e) {
        // Handle permission errors etc
      }
    }
  }

  void _toggleExpand() {
    setState(() {
      _isExpanded = !_isExpanded;
    });
    if (_isExpanded) _loadChildren();
  }

  void _createNew(bool isFile) async {
    // Simple dialog to get name
    String? name = await showDialog<String>(
      context: context,
      builder: (ctx) {
        String value = '';
        return AlertDialog(
          title: Text(isFile ? "New File" : "New Folder"),
          content: TextField(
            autofocus: true,
            onChanged: (v) => value = v,
            decoration: const InputDecoration(hintText: "Name"),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, value),
              child: const Text("Create"),
            ),
          ],
        );
      },
    );

    if (name != null && name.isNotEmpty) {
      final parentPath = widget.entity is Directory
          ? widget.entity.path
          : widget.entity.parent.path;
      final newPath = p.join(parentPath, name);

      try {
        if (isFile) {
          await File(newPath).create();
        } else {
          await Directory(newPath).create();
        }
        // Refresh children
        _loadChildren();
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text("Error: $e")));
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDir = widget.entity is Directory;
    final name = p.basename(widget.entity.path);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onSecondaryTapUp: (details) {
            // Right click context menu
            if (isDir) {
              showMenu(
                context: context,
                position: RelativeRect.fromLTRB(
                  details.globalPosition.dx,
                  details.globalPosition.dy,
                  details.globalPosition.dx,
                  details.globalPosition.dy,
                ),
                items: [
                  PopupMenuItem(
                    child: const Text("New File"),
                    onTap: () =>
                        Future.delayed(Duration.zero, () => _createNew(true)),
                  ),
                  PopupMenuItem(
                    child: const Text("New Folder"),
                    onTap: () =>
                        Future.delayed(Duration.zero, () => _createNew(false)),
                  ),
                ],
              );
            }
          },
          onTap: () {
            if (isDir) {
              _toggleExpand();
            } else {
              widget.onFileOpen(widget.entity as File);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 2.0, horizontal: 4.0),
            child: Row(
              children: [
                Icon(
                  isDir
                      ? (_isExpanded
                            ? Icons.keyboard_arrow_down
                            : Icons.keyboard_arrow_right)
                      : Icons.insert_drive_file_outlined,
                  size: 16,
                  color: isDir ? Colors.white70 : Colors.blueAccent,
                ),
                const SizedBox(width: 4),
                Text(
                  name,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
        if (_isExpanded && isDir)
          Padding(
            padding: const EdgeInsets.only(left: 12.0),
            child: Column(
              children: [
                if (widget.isRoot)
                  ProjectTestResults(
                    projectPath: widget.entity.path,
                    onOpenStackTrace: widget.onOpenStackTrace!,
                  ),
               ..._children.map(
  (e) => _FileTreeItem(
    entity: e,
    onFileOpen: widget.onFileOpen,
    onOpenStackTrace: widget.onOpenStackTrace,
  ),
),
              ],
            ),
          ),
      ],
    );
  }
}
