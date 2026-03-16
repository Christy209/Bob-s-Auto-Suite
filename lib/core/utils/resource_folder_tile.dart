import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:file_picker/file_picker.dart';
import '../../core/utils/file_system_utils.dart';
import 'package:super_drag_and_drop/super_drag_and_drop.dart';

/// A specialized widget for the 'Resources' folder that manages file imports
/// and enforces the 20-file limit.
class ResourceFolderTile extends StatefulWidget {
  final String path;

  const ResourceFolderTile({
    super.key,
    required this.path,
  });

  @override
  State<ResourceFolderTile> createState() => _ResourceFolderTileState();
}

class _ResourceFolderTileState extends State<ResourceFolderTile> {
  List<FileSystemEntity> _files = [];
  bool _isImporting = false;
  bool _isDraggingOver = false;

  @override
  void initState() {
    super.initState();
    _refreshFiles();
  }

  /// Refreshes the list of files from the file system.
  Future<void> _refreshFiles() async {
    final dir = Directory(widget.path);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }

    final List<FileSystemEntity> files = [];
    await for (final entity in dir.list(followLinks: false)) {
      if (entity is File) {
        files.add(entity);
      }
    }

    // Sort files alphabetically for display
    files.sort((a, b) => p
        .basename(a.path)
        .toLowerCase()
        .compareTo(p.basename(b.path).toLowerCase()));

    if (mounted) {
      setState(() {
        _files = files;
      });
    }
  }

  /// Handles the file import process using FilePicker.
  Future<void> _handleImport() async {
    if (_isImporting) return;

    // Pre-check limit
    if (_files.length >= 20) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Limit reached: Maximum 20 files allowed.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    setState(() => _isImporting = true);

    try {
      // Allow picking multiple files
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        allowMultiple: true,
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls', 'xlsm', 'properties'],
      );

      if (result != null) {
        final paths = result.paths.whereType<String>().toList();
        
        // The util function enforces the total count limit logic
        await importFilesToDirectory(widget.path, paths);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Successfully imported ${paths.length} files.'),
              backgroundColor: Colors.green,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Import error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      // Always refresh the UI state after an attempt
      try {
        await _refreshFiles();
      } catch (e) {
        debugPrint('Error refreshing files: $e');
      }
      if (mounted) {
        setState(() => _isImporting = false);
      }
    }
  }

  /// Deletes a file and refreshes the UI.
  Future<void> _handleDelete(FileSystemEntity file) async {
    try {
      await file.delete();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Deleted "${p.basename(file.path)}"'),
            backgroundColor: Colors.grey[700],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error deleting file: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      // Always refresh the file list after a delete attempt
      await _refreshFiles();
    }
  }

  /// Handles files dropped onto the widget.
  Future<void> _handleDroppedFiles(PerformDropEvent event) async {
    final List<String> paths = [];

    // Extract paths from dropped items
    for (final item in event.session.items) {
      final reader = item.dataReader;
      if (reader != null && reader.canProvide(Formats.fileUri)) {
        final completer = Completer<String?>();
        reader.getValue<Uri>(Formats.fileUri, (Uri? value) {
          completer.complete(value?.toFilePath());
        }, onError: (error) {
          completer.complete(null);
        });
        final path = await completer.future;
        if (path != null) paths.add(path);
      }
    }

    if (paths.isEmpty) return;

    // Filter by allowed extensions
    final validExtensions = ['xlsx', 'xls', 'xlsm', 'properties'];
    final validPaths = paths.where((path) {
      final ext = p.extension(path).toLowerCase().replaceAll('.', '');
      return validExtensions.contains(ext);
    }).toList();

    if (validPaths.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'No valid files dropped. Allowed: xlsx, xls, xlsm, properties'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    // Import valid files
    try {
      await importFilesToDirectory(widget.path, validPaths);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Successfully imported ${validPaths.length} files.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Import error: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      await _refreshFiles();
    }
  }

  @override
  Widget build(BuildContext context) {
    final int fileCount = _files.length;
    final bool canImport = fileCount < 20;

    return DropRegion(
      formats: Formats.standardFormats,
      hitTestBehavior: HitTestBehavior.opaque,
      onDropOver: (event) {
        final item =
            event.session.items.isEmpty ? null : event.session.items.first;
        if (item != null && item.canProvide(Formats.fileUri)) {
          return DropOperation.copy;
        }
        return DropOperation.none;
      },
      onDropEnter: (_) => setState(() => _isDraggingOver = true),
      onDropLeave: (_) => setState(() => _isDraggingOver = false),
      onPerformDrop: _handleDroppedFiles,
      child: Container(
        color: _isDraggingOver
            ? Colors.blue.withOpacity(0.1)
            : Colors.transparent,
        child: ExpansionTile(
          leading: const Icon(Icons.folder_special, color: Colors.orange),
          title: const Text("Resources"),
          subtitle: Text("$fileCount / 20 files imported"),
          trailing: PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'Options',
            onSelected: (value) {
              if (value == 'import') _handleImport();
            },
            itemBuilder: (context) => [
              if (canImport)
                PopupMenuItem(
                  value: 'import',
                  enabled: !_isImporting,
                  child: Text('Import Files... (${20 - fileCount} remaining)'),
                )
              else
                const PopupMenuItem(
                  enabled: false,
                  child: Text('Import Limit Reached (20/20)'),
                ),
            ],
          ),
          onExpansionChanged: (expanded) {
            if (expanded) _refreshFiles();
          },
          children: [
            ..._files.map((file) {
              return ListTile(
          leading: const Icon(Icons.description_outlined, size: 20),
          title: Text(
            p.basename(file.path),
            style: const TextStyle(fontSize: 13),
          ),
          dense: true,
          contentPadding: const EdgeInsets.only(left: 32.0, right: 16.0),
          trailing: IconButton(
            icon: const Icon(Icons.delete_outline, size: 20),
            tooltip: 'Delete File',
            onPressed: () => _handleDelete(file),
          ),
        );
            }),
          ],
        ),
      ),
    );
  }
}