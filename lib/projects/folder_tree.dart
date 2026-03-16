import 'dart:io';
import 'package:path/path.dart' as p;
import 'package:flutter/material.dart';
import 'package:xml/xml.dart';
import 'package:excel/excel.dart' hide Border;
import 'package:flutter/services.dart';
// removed unused import 'dart:typed_data'
import 'dart:async';
import 'dart:convert';
import 'package:file_picker/file_picker.dart';
import 'package:archive/archive_io.dart';
import 'package:desktop_drop/desktop_drop.dart';
import '../services/maven_runner.dart';
import '../execution/live_execution_screen.dart';
import '../services/workspace_service.dart';
import '../execution/models/execution_result.dart';
import '../reports/reports_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/debugger_service.dart';

import '../services/help_screen.dart';

import '../core/utils/file_system_utils.dart';
import '../execution/run_options_dialog.dart';

class FolderTree extends StatefulWidget {
  final Directory directory;
  final Function(Widget, String)? onNavigateToFullScreen;

  const FolderTree({
    super.key,
    required this.directory,
    this.onNavigateToFullScreen,
  });

  @override
  State<FolderTree> createState() => _FolderTreeState();
}

class _FolderTreeState extends State<FolderTree> {
  File? _selectedFile;
  late Directory dir;
  Directory? resourceDir;
  late final TextEditingController _editorController;
  String? _selectedFolderPath;
  bool _loadingFile = false;
  bool _savingFile = false;
  bool _isExcelFile = false;
  Map<String, List<List<String>>>? _excelSheets;
  String? _selectedSheetName;
  StreamSubscription<FileSystemEvent>? _fsWatcher;
  FileSystemEntity? _clipboardEntity;
  bool _isCut = false;
  bool _openingRunAs = false;
  bool _openingDebugAs = false;
  late DebuggerService _debuggerService;
  bool _buildAutomatically = true;
  DebuggerState _debuggerState = DebuggerState.disconnected;
  ValueNotifier<ExecutionResult?>? _projectNotifier;
  File? _lastEditFile;
  final List<File> _editHistory = [];
  int _editHistoryIndex = -1;
  final FocusNode _editorFocusNode = FocusNode();

  // DnD state\n  DropEvent? _dragEvent;
  String? _dragSourcePath;
  bool _isControlPressed = false;
  bool _isDraggingOver = false;

  // Drop zone tracking - multiple zones can be active
  String? _currentDropZonePath;

  // For navigation history
  final List<File> _navigationHistory = [];
  int _navigationIndex = -1;
  bool _isNavigating =
      false; // To prevent adding to history when using back/forward

@override
  void initState() {
    super.initState();
    dir = widget.directory;
    resourceDir = _findResourceDir();
    MavenRunner.currentExecution.addListener(_onExecutionStateChanged);
    _editorController = TextEditingController();
    _debuggerService = DebuggerService.instance;
    _debuggerService.state.addListener(_onDebuggerStateChanged);
    _projectNotifier = WorkspaceService.getNotifier(widget.directory.path);
    _projectNotifier?.addListener(_onExecutionStateChanged);
    // Watch the project directory for filesystem changes and refresh UI.
    try {
      _fsWatcher = Directory(widget.directory.path)
          .watch(recursive: true)
          .listen((event) {
            if (!mounted) return;
            setState(() {});
          });
    } catch (_) {
      // ignore watcher errors on unsupported platforms
    }
  }

  Directory? _findResourceDir() {
    try {
      for (var ent in dir.listSync(followLinks: false)) {
        if (ent is Directory && p.basename(ent.path).toLowerCase() == 'resources') {
          return ent;
        }
      }
    } catch (e) {
      debugPrint('Error finding resourceDir: $e');
    }
    return null;
  }

  void _onDebuggerStateChanged() {
    if (mounted) {
      setState(() {
        _debuggerState = _debuggerService.state.value;
      });
    }
  }

  void _updateNavigationHistory(File file) {
    // If we are not at the end of the history, clear the future
    if (_navigationIndex < _navigationHistory.length - 1) {
      _navigationHistory.removeRange(
        _navigationIndex + 1,
        _navigationHistory.length,
      );
    }

    // Avoid adding the same file consecutively
    if (_navigationHistory.isNotEmpty &&
        _navigationHistory.last.path == file.path) {
      return;
    }

    _navigationHistory.add(file);
    _navigationIndex = _navigationHistory.length - 1;
  }

  Future<void> _navigateBack() async {
    if (_navigationIndex > 0) {
      _isNavigating = true;
      _navigationIndex--;
      await _openFile(_navigationHistory[_navigationIndex]);
      _isNavigating = false;
      if (mounted) setState(() {});
    }
  }

  Future<void> _navigateForward() async {
    if (_navigationIndex < _navigationHistory.length - 1) {
      _isNavigating = true;
      _navigationIndex++;
      await _openFile(_navigationHistory[_navigationIndex]);
      _isNavigating = false;
      if (mounted) setState(() {});
    }
  }

  void _navigateNextItem() {
    if (_selectedFile == null) return;
    try {
      final parent = _selectedFile!.parent;
      final entities = parent.listSync();
      final files = entities.whereType<File>().toList()
        ..sort(
          (a, b) => p
              .basename(a.path)
              .toLowerCase()
              .compareTo(p.basename(b.path).toLowerCase()),
        );

      final index = files.indexWhere((f) => f.path == _selectedFile!.path);
      if (index != -1 && index < files.length - 1) {
        _openFile(files[index + 1]);
      }
    } catch (e) {
      debugPrint('Error navigating next: $e');
    }
  }

  void _navigatePreviousItem() {
    if (_selectedFile == null) return;
    try {
      final parent = _selectedFile!.parent;
      final entities = parent.listSync();
      final files = entities.whereType<File>().toList()
        ..sort(
          (a, b) => p
              .basename(a.path)
              .toLowerCase()
              .compareTo(p.basename(b.path).toLowerCase()),
        );

      final index = files.indexWhere((f) => f.path == _selectedFile!.path);
      if (index > 0) {
        _openFile(files[index - 1]);
      }
    } catch (e) {
      debugPrint('Error navigating previous: $e');
    }
  }

  void _updateEditHistory(File file) {
    // If we are not at the end of the history, clear the future
    if (_editHistoryIndex < _editHistory.length - 1) {
      _editHistory.removeRange(_editHistoryIndex + 1, _editHistory.length);
    }

    // Avoid adding the same file consecutively
    if (_editHistory.isNotEmpty && _editHistory.last.path == file.path) {
      return;
    }

    _editHistory.add(file);
    _editHistoryIndex = _editHistory.length - 1;
    if (mounted) setState(() {});
  }

  void _navigatePreviousEditLocation() {
    if (_editHistoryIndex > 0) {
      _isNavigating = true;
      _editHistoryIndex--;
      _openFile(_editHistory[_editHistoryIndex]);
      _isNavigating = false;
      if (mounted) setState(() {});
    }
  }

  void _navigateNextEditLocation() {
    if (_editHistoryIndex < _editHistory.length - 1) {
      _isNavigating = true;
      _editHistoryIndex++;
      _openFile(_editHistory[_editHistoryIndex]);
      _isNavigating = false;
      if (mounted) setState(() {});
    }
  }

  void _goInto() {
    if (_selectedFile != null) {
      _openFile(_selectedFile!);
    }
  }

  Future<void> _openFromClipboard() async {
    final clipboardData = await Clipboard.getData(Clipboard.kTextPlain);
    final pathFromClipboard = clipboardData?.text?.trim();

    if (pathFromClipboard == null || pathFromClipboard.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Clipboard is empty or does not contain text.'),
          ),
        );
      }
      return;
    }

    try {
      final file = File(pathFromClipboard);
      if (await file.exists()) {
        // Security check: ensure the file is within the project directory
        if (!p.isWithin(widget.directory.path, file.path)) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Cannot open file outside of the project workspace.',
                ),
              ),
            );
          }
          return;
        }
        await _openFile(file);
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'File path from clipboard does not exist: "$pathFromClipboard"',
              ),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Invalid file path from clipboard: $e')),
        );
      }
    }
  }

  void _onExecutionStateChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  Future<void> _showCreateFolderDialog(
    BuildContext context, {
    String? parentPath,
  }) async {
    final TextEditingController controller = TextEditingController();
    final res = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Folder'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText:
                'Relative path (e.g. src/main/java/com/mycompany/newpkg)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (res == null || res.isEmpty) return;

    try {
      final targetBase = parentPath ?? widget.directory.path;
      final absPath = p.join(targetBase, res);
      await Directory(absPath).create(recursive: true);
      if (!mounted) return;
      setState(() {});
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Folder created: $res')));
      }
    } catch (e) {
      if (!mounted) return;
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to create folder: $e')));
      }
    }
  }

  Future<void> _importFile(
    String targetDirectoryPath, {
    List<String> allowedExtensions = const [
      'xlsx',
      'xls',
      'csv',
      'txt',
      'java',
    ],
  }) async {
    try {
      final targetDir = Directory(targetDirectoryPath);
      int existingFileCount = 0;
      if (await targetDir.exists()) {
        existingFileCount = targetDir.listSync().whereType<File>().length;
      }

      if (existingFileCount >= 20) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Folder is full (20 files max).'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: allowedExtensions,
        allowMultiple: true,
      );

      if (result != null && result.files.isNotEmpty) {
        if (existingFileCount + result.files.length > 20) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Cannot import ${result.files.length} file(s). The folder can hold a maximum of 20 files. It currently has $existingFileCount.',
                ),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }

        final sourcePaths = result.paths.whereType<String>().toList();
        await importFilesToDirectory(targetDirectoryPath, sourcePaths);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '${sourcePaths.length} file(s) imported successfully',
              ),
            ),
          );
          setState(() {});
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to import files: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _importFilesToResourceFolder(
    BuildContext context,
    String resourceFolderPath,
  ) async {
    try {
      final resourceDir = Directory(resourceFolderPath);
      int existingFileCount = 0;
      if (await resourceDir.exists()) {
        existingFileCount = resourceDir.listSync().whereType<File>().length;
      }

      if (existingFileCount >= 20) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Resources folder is full (20 files max).'),
              backgroundColor: Colors.orange,
            ),
          );
        }
        return;
      }

      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['xlsx', 'xls', 'csv'],
        allowMultiple: true,
      );

      if (result != null && result.files.isNotEmpty) {
        if (existingFileCount + result.files.length > 20) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  'Cannot import ${result.files.length} file(s). The folder can hold a maximum of 20 files. It currently has $existingFileCount.',
                ),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }

        int importedCount = 0;
        for (final platformFile in result.files) {
          if (platformFile.path != null) {
            final sourceFile = File(platformFile.path!);
            final fileName = p.basename(sourceFile.path);
            final targetPath = p.join(resourceFolderPath, fileName);

            try {
              await sourceFile.copy(targetPath);
              importedCount++;
            } catch (e) {
              debugPrint('Failed to copy ${sourceFile.path}: $e');
            }
          }
        }

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '$importedCount file(s) imported to Resources folder',
              ),
              backgroundColor: Colors.green,
            ),
          );
          setState(() {});
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('An error occurred during file import: $e')),
        );
      }
    }
  }

  /// Handle drop for any folder - general implementation
  Future<void> _handleGeneralDrop(
    BuildContext context,
    String targetDirPath,
    List<String> droppedFilePaths, {
    bool isCopy = false,
  }) async {
    setState(() {
      _isDraggingOver = false;
      _currentDropZonePath = null;
    });

    if (droppedFilePaths.isEmpty) return;

    final targetDir = Directory(targetDirPath);
    int successCount = 0;

    try {
      await targetDir.create(recursive: true);
      for (final sourcePath in droppedFilePaths) {
        final type = await FileSystemEntity.type(sourcePath);
        FileSystemEntity sourceEntity;
        if (type == FileSystemEntityType.file) {
          sourceEntity = File(sourcePath);
        } else if (type == FileSystemEntityType.directory) {
          sourceEntity = Directory(sourcePath);
        } else {
          // Skips if not found, is a link, or other.
          continue;
        }
        if (!await sourceEntity.exists()) continue;

        final baseName = p.basename(sourcePath);
        final targetPath = p.join(targetDirPath, baseName);

        // Validate target path is within project
        if (!p.isWithin(widget.directory.path, targetPath)) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Cannot drop outside project: $baseName'),
              backgroundColor: Colors.red,
            ),
          );
          continue;
        }

        try {
          if (isCopy) {
            if (sourceEntity is File) {
              await (sourceEntity as File).copy(targetPath);
            } else if (sourceEntity is Directory) {
              await _copyDirectory(
                sourceEntity as Directory,
                Directory(targetPath),
              );
            }
          } else {
            // Move
            await sourceEntity.rename(targetPath);
          }
          successCount++;
        } catch (e) {
          debugPrint('Failed to drop $sourcePath to $targetPath: $e');
        }
      }

      if (successCount > 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '$successCount item(s) ${isCopy ? 'copied' : 'moved'} to ${p.basename(targetDirPath)}',
            ),
            backgroundColor: Colors.green,
          ),
        );
        setState(() {}); // Refresh tree
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No items could be dropped'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Drop failed: $e'), backgroundColor: Colors.red),
      );
    }
  }

  /// Handle dropped files into the resources folder (special Excel handling)
  Future<void> _handleDroppedFiles(
    BuildContext context,
    String resourceFolderPath,
    List<String> droppedFilePaths,
  ) async {
    setState(() {
      _isDraggingOver = false;
      _currentDropZonePath = null;
    });
    if (droppedFilePaths.isEmpty) return;

    try {
      int importedCount = 0;
      for (final filePath in droppedFilePaths) {
        final sourceFile = File(filePath);
        if (!await sourceFile.exists()) continue;

        final fileName = p.basename(filePath);

        // Validate file type
        final lowerFileName = fileName.toLowerCase();
        if (!lowerFileName.endsWith('.xlsx') &&
            !lowerFileName.endsWith('.xls') &&
            !lowerFileName.endsWith('.xlsm')) {
          debugPrint('Skipping non-Excel file: $fileName');
          continue;
        }

        final targetPath = p.join(resourceFolderPath, fileName);

        try {
          await sourceFile.copy(targetPath);
          importedCount++;
        } catch (e) {
          debugPrint('Failed to copy $filePath: $e');
        }
      }

      if (mounted) {
        if (importedCount > 0) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                '$importedCount file(s) imported to Resources folder',
              ),
              backgroundColor: Colors.green,
            ),
          );
          setState(() {}); // Refresh UI
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'No valid files to import. Only Excel files (.xlsx, .xls, .xlsm) are supported.',
              ),
              backgroundColor: Colors.orange,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to import files: $e')));
      }
    }
  }

  Widget _buildDropTarget({
    required BuildContext context,
    required String targetPath,
    required Widget child,
    required bool isTopLevelResourceFolder,
  }) {
    return DropTarget(
      onDragDone: (details) {
        final paths = details.files.map((f) => f.path).toList();
        if (isTopLevelResourceFolder) {
          _handleDroppedFiles(context, targetPath, paths);
        } else {
          _handleGeneralDrop(
            context,
            targetPath,
            paths,
            isCopy: _isControlPressed,
          );
        }
        setState(() {
          _isDraggingOver = false;
          _currentDropZonePath = null;
        });
      },
      onDragEntered: (details) {
        setState(() {
          _isDraggingOver = true;
          _currentDropZonePath = targetPath;
        });
      },
      onDragExited: (details) {
        setState(() {
          _isDraggingOver = false;
          _currentDropZonePath = null;
        });
      },
      child: Container(
        color: _isDraggingOver && _currentDropZonePath == targetPath
            ? Theme.of(context).primaryColor.withOpacity(0.2)
            : Colors.transparent,
        child: child,
      ),
    );
  }

  Future<void> _showCreatePackageDialog(BuildContext context) async {
    final TextEditingController packageController = TextEditingController();
    String selectedLocation = 'both'; // Options: 'main', 'test', 'both'

    final res = await showDialog<Map<String, String>?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create Package'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: packageController,
                decoration: const InputDecoration(
                  labelText: 'Package name (e.g. com.example.test)',
                  hintText: 'Use dots to separate package levels',
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue: selectedLocation,
                decoration: const InputDecoration(labelText: 'Create in'),
                items: [
                  const DropdownMenuItem(
                    value: 'main',
                    child: Text('src/main/java'),
                  ),
                  const DropdownMenuItem(
                    value: 'test',
                    child: Text('src/test/java'),
                  ),
                  const DropdownMenuItem(
                    value: 'both',
                    child: Text('Both src/main/java and src/test/java'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) selectedLocation = value;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop({
              'package': packageController.text.trim(),
              'location': selectedLocation,
            }),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (res == null || res['package']!.isEmpty) return;

    final packageName = res['package']!;
    final location = res['location']!;

    // Validate package name format
    if (!RegExp(
      r'^[a-zA-Z_][a-zA-Z0-9_]*(\.[a-zA-Z_][a-zA-Z0-9_]*)*$',
    ).hasMatch(packageName)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid package name format')),
      );
      return;
    }

    try {
      await createPackageInProject(
        widget.directory.path,
        packageName,
        location: location,
        createMainClass: false,
      );

      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Package created: $packageName')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to create package: $e')));
    }
  }

  Future<void> _showCreateFileDialog(BuildContext context) async {
    final TextEditingController filenameController = TextEditingController();

    // Build list of candidate folders relative to project root
    final sep = Platform.pathSeparator;
    final candidates = <String>[];
    final base = widget.directory.path;
    final srcMain = 'src${sep}main${sep}java';
    final srcTest = 'src${sep}test${sep}java';
    final resMain = 'src${sep}main${sep}resources';
    final resTest = 'src${sep}test${sep}resources';

    if (Directory(p.join(base, srcMain)).existsSync()) candidates.add(srcMain);
    if (Directory(p.join(base, srcTest)).existsSync()) candidates.add(srcTest);
    if (Directory(p.join(base, resMain)).existsSync()) candidates.add(resMain);
    if (Directory(p.join(base, resTest)).existsSync()) candidates.add(resTest);

    // Always offer common options even if they don't exist yet
    if (!candidates.contains(srcMain)) candidates.add(srcMain);
    if (!candidates.contains(srcTest)) candidates.add(srcTest);
    if (!candidates.contains(resMain)) candidates.add(resMain);
    if (!candidates.contains(resTest)) candidates.add(resTest);

    String selectedFolder = candidates.isNotEmpty ? candidates.first : '';

    final res = await showDialog<bool?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create File'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Dropdown for folder selection
              DropdownButtonFormField<String>(
                initialValue: selectedFolder,
                decoration: const InputDecoration(labelText: 'Folder'),
                items: candidates
                    .map((f) => DropdownMenuItem(value: f, child: Text(f)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) selectedFolder = v;
                },
              ),
              const SizedBox(height: 8),
              // Filename input (no contents in dialog)
              TextField(
                controller: filenameController,
                decoration: const InputDecoration(
                  labelText: 'File name (e.g. App.java)',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (res != true) return;

    final fileName = filenameController.text.trim();
    if (fileName.isEmpty) return;

    // Prevent path traversal or invalid names
    if (fileName.contains('/') || fileName.contains('\\')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('File name must not contain path separators'),
        ),
      );
      return;
    }

    final rel = p.join(selectedFolder, fileName);

    try {
      await createFileInProject(
        widget.directory.path,
        rel,
        contents: '',
        overwrite: true,
      );
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('File created')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to create file: $e')));
    }
  }

  Future<void> _showCreateFileDialogInPath(
    BuildContext context,
    String inPath,
  ) async {
    final TextEditingController filenameController = TextEditingController();

    final res = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Create File in "${p.basename(inPath)}"'),
        content: TextField(
          controller: filenameController,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'File name (e.g. config.properties)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.of(ctx).pop(filenameController.text.trim()),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (res == null || res.isEmpty) return;

    // Prevent path traversal
    if (res.contains('/') || res.contains('\\')) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('File name cannot contain path separators.'),
          ),
        );
      }
      return;
    }

    try {
      // Use the provided path directly
      final newFilePath = p.join(inPath, res);
      final newFile = File(newFilePath);

      // Security check: ensure path is within project
      if (!p.isWithin(widget.directory.path, newFile.path)) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Cannot create file outside project workspace.'),
            ),
          );
        }
        return;
      }

      await newFile.create(recursive: true);
      if (!mounted) return;
      setState(() {}); // Refresh tree
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('File created: $res')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to create file: $e')));
      }
    }
  }

  Future<void> _confirmDeleteFile(BuildContext context, File file) async {
    final fileName = file.uri.pathSegments.last;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "$fileName"'),
        content: const Text('Do you want to delete this file?'),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                if (await file.exists()) {
                  await file.delete();
                  debugPrint('File deleted: ${file.path}');
                }
              } catch (e) {
                debugPrint('File delete failed: $e');
                if (mounted) {
                  showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Delete Failed'),
                      content: Text(e.toString()),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('OK'),
                        ),
                      ],
                    ),
                  );
                }
                return;
              }

              if (mounted) {
                setState(() => _selectedFile = null);
              }
            },
          ),
        ],
      ),
    );
  }

  Future<void> _showExportDialog(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (ctx) => _ExportWizardDialog(
        onExportToFileSystem: () => _exportToFileSystem(context),
        onExportToArchiveFile: () => _exportToArchiveFile(context),
      ),
    );
  }

  Future<void> _exportToFileSystem(BuildContext context) async {
    try {
      // Let the user pick a destination directory.
      String? destinationParentPath = await FilePicker.platform
          .getDirectoryPath(
            dialogTitle: 'Select a destination folder for the export',
          );

      if (destinationParentPath != null) {
        final sourceDir = widget.directory;
        final sourceDirName = p.basename(sourceDir.path);
        final destinationDir = Directory(
          p.join(destinationParentPath, sourceDirName),
        );

        // Check for conflicts.
        if (await destinationDir.exists()) {
          final overwrite = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Folder Exists'),
              content: Text(
                'The folder "$sourceDirName" already exists in the destination. Do you want to overwrite it?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Overwrite'),
                ),
              ],
            ),
          );
          if (overwrite != true) return; // User cancelled.
          await destinationDir.delete(recursive: true);
        }

        // Perform the copy.
        await _copyDirectory(sourceDir, destinationDir);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Project "$sourceDirName" exported successfully.'),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to export project: $e')));
      }
    }
  }

  Future<void> _exportToArchiveFile(BuildContext context) async {
    await showDialog(
      context: context,
      builder: (ctx) =>
          _ArchiveFileExportDialog(rootDirectory: widget.directory),
    );
  }

  Future<void> _showOpenResourceDialog() async {
    await showDialog(
      context: context,
      builder: (ctx) => _OpenResourceDialog(
        projectDirectory: widget.directory,
        onFileSelected: (file) {
          _openFile(file);
        },
      ),
    );
  }

  Future<void> _showOpenTypeDialog() async {
    await showDialog(
      context: context,
      builder: (ctx) => _OpenTypeDialog(
        projectDirectory: widget.directory,
        onFileSelected: (file) {
          _openFile(file);
        },
      ),
    );
  }

  @override
  void dispose() {
    MavenRunner.currentExecution.removeListener(_onExecutionStateChanged);
    _projectNotifier?.removeListener(_onExecutionStateChanged);
    _debuggerService.state.removeListener(_onDebuggerStateChanged);
    _fsWatcher?.cancel();
    _editorController.dispose();
    _editorFocusNode.dispose();
    super.dispose();
  }

  Future<void> _showExecutionDialog(
    BuildContext context,
    Directory projectDir,
  ) async {
    await showDialog(
      context: context,
      builder: (BuildContext context) {
        return ExecutionDialog(
          projectDir: projectDir,
          onRunTest: (testCase, mode) {
            // A common way to pass modes to Maven is via system properties.
            final mavenArgs = [
              'test',
              '-Dtest=$testCase',
              '-DexecutionMode=$mode', // e.g. -DexecutionMode=headless
            ];

            final stream = _runLocalMavenCommand(projectDir.path, mavenArgs);
            _navigateToConsole(stream);

            ScaffoldMessenger.of(this.context).showSnackBar(
              SnackBar(
                content: Text('Executing "$testCase" in $mode mode...'),
                backgroundColor: Colors.green,
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openFile(File file) async {
    const externalExtensions = [
      '.xlsx',
      '.xls',
      '.xlsm',
      '.docx',
      '.doc',
      '.pdf',
      '.html',
      '.htm',
    ];
    if (externalExtensions.any(
      (ext) => p.basename(file.path).toLowerCase().endsWith(ext),
    )) {
      await _openExternalFile(file);
    } else {
      await _openFileInEditor(file);
    }
  }

  Future<void> _openFileInEditor(File file) async {
    setState(() {
      _selectedFile = file;
      _loadingFile = true;
      _editorController.text = '';
      _isExcelFile = false;
      _excelSheets = null;
      _selectedSheetName = null;
    });

    if (!_isNavigating) _updateNavigationHistory(file);

    try {
      final fileName = file.uri.pathSegments.last.toLowerCase();

      // Check if file is Excel (including .xlsm macro-enabled workbooks)
      final isExcel =
          fileName.endsWith('.xlsx') ||
          fileName.endsWith('.xls') ||
          fileName.endsWith('.xlsm');

      if (isExcel) {
        _isExcelFile = true;
        final bytes = await file.readAsBytes();
        final excel = Excel.decodeBytes(bytes);
        _excelSheets = {};
        for (var table in excel.tables.keys) {
          final sheet = excel.tables[table]!;
          List<List<String>> sheetData = [];
          for (var row in sheet.rows) {
            sheetData.add(
              row.map((cell) => cell?.value?.toString() ?? '').toList(),
            );
          }
          _excelSheets![table] = sheetData;
        }
        _selectedSheetName = _excelSheets!.keys.first;
      } else {
        _editorController.text = await file.readAsString();
      }
    } catch (e) {
      _editorController.text = 'Error loading file: $e';
    } finally {
      setState(() {
        _loadingFile = false;
      });
    }
  }

  Future<void> _saveCurrentFile() async {
    if (_selectedFile == null) return;
    setState(() {
      _savingFile = true;
      _lastEditFile = _selectedFile;
      _updateEditHistory(_selectedFile!);
    });
    try {
      await _selectedFile!.writeAsString(_editorController.text);
      if (!mounted) return;
      // ignore: use_build_context_synchronously
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('File saved')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to save file: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _savingFile = false;
        });
      }
    }
  }

  Future<void> _openExternalFile(File file) async {
    if (!_isNavigating) _updateNavigationHistory(file);

    // Update the UI to show that we are not editing this file internally.
    setState(() {
      _selectedFile = file;
      _loadingFile = false;
      _editorController.text =
          'This file type is opened in an external application.';
      _isExcelFile = false;
      _excelSheets = null;
      _selectedSheetName = null;
    });

    try {
      final fileName = file.path.toLowerCase();
      final isWordDoc = fileName.endsWith('.docx') || fileName.endsWith('.doc');

      if (Platform.isWindows) {
        if (isWordDoc) {
          // For Word documents, try to open specifically in Microsoft Word
          // Try common Microsoft Word installation paths
          final wordPaths = [
            r'C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE',
            r'C:\Program Files\Microsoft Office\root\Office15\WINWORD.EXE',
            r'C:\Program Files\Microsoft Office 16\root\Office16\WINWORD.EXE',
            r'C:\Program Files\Microsoft Office 15\root\Office15\WINWORD.EXE',
            r'C:\Program Files (x86)\Microsoft Office\root\Office16\WINWORD.EXE',
            r'C:\Program Files (x86)\Microsoft Office\root\Office15\WINWORD.EXE',
            r'C:\Program Files (x86)\Microsoft Office 16\root\Office16\WINWORD.EXE',
            r'C:\Program Files (x86)\Microsoft Office 15\root\Office15\WINWORD.EXE',
            r'C:\Program Files (x86)\Microsoft Office\Office12\WINWORD.EXE',
            r'C:\Program Files\Microsoft Office\Office12\WINWORD.EXE',
          ];

          String? wordExePath;
          for (final path in wordPaths) {
            if (File(path).existsSync()) {
              wordExePath = path;
              break;
            }
          }

          if (wordExePath != null) {
            // Open with Microsoft Word
            final result = await Process.run('cmd', [
              '/c',
              'start',
              '""',
              wordExePath,
              file.path,
            ]);

            if (result.exitCode != 0) {
              throw Exception(
                'Failed to open Word document. Exit code: ${result.exitCode}\nError: ${result.stderr}',
              );
            }
            return;
          } else {
            // Microsoft Word not found, show a message
            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Microsoft Word not found. Opening with default application.',
                  ),
                ),
              );
            }
            // Fall back to default application
          }
        }

        // Use Process.run to get exit code and error feedback.
        // The syntax 'cmd /c start "" "path"' is the most reliable way to open
        // a file with its default application on Windows, especially with spaces in the path.
        final result = await Process.run('cmd', [
          '/c',
          'start',
          '""',
          file.path,
        ]);

        if (result.exitCode != 0) {
          // If the command fails, show the error.
          throw Exception(
            'Failed to open file. Exit code: ${result.exitCode}\nError: ${result.stderr}',
          );
        }
      } else if (Platform.isMacOS) {
        if (isWordDoc) {
          // On Mac, try to open with Microsoft Word
          await Process.run('open', ['-a', 'Microsoft Word', file.path]);
        } else {
          await Process.run('open', [file.path]);
        }
      } else if (Platform.isLinux) {
        if (isWordDoc) {
          // On Linux, try to open with LibreOffice Writer or Microsoft Word
          await Process.run('libreoffice', ['--writer', file.path]);
        } else {
          await Process.run('xdg-open', [file.path]);
        }
      } else {
        final uri = file.uri;
        if (!await launchUrl(uri)) {
          throw Exception('Could not launch ${file.path}');
        }
      }
    } catch (e) {
      if (mounted) {
        // ignore: use_build_context_synchronously
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error opening file: $e')));
      }
    }
  }

  Widget _buildTestOutputSection(
    BuildContext context,
    Directory testOutputDir,
  ) {
    final testReportsDir = Directory(p.join(testOutputDir.path, 'TestReports'));

    if (!testReportsDir.existsSync()) {
      return ExpansionTile(
        leading: const Icon(Icons.folder, color: Colors.grey),
        title: const Text(
          'test-output',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        children: const [
          ListTile(dense: true, title: Text('No TestReports folder found')),
        ],
      );
    }

    return ExpansionTile(
      leading: const Icon(Icons.folder, color: Colors.grey),
      title: const Text(
        'test-output',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      children: [_genericFolderSection(context, 'TestReports', testReportsDir)],
    );
  }

  /// Builds a nested folder tree widget recursively
  Widget _buildNestedFolderTree(
    BuildContext context,
    String folderName,
    Directory dir,
  ) {
    try {
      if (!dir.existsSync()) {
        return const SizedBox.shrink();
      }

      // Get immediate children (directories and files)
      final entities = dir.listSync(recursive: false);
      final childDirs = entities.whereType<Directory>().toList();
      final childFiles = entities.whereType<File>().toList();

      // Sort alphabetically
      childDirs.sort(
        (a, b) => p
            .basename(a.path)
            .toLowerCase()
            .compareTo(p.basename(b.path).toLowerCase()),
      );
      childFiles.sort(
        (a, b) => p
            .basename(a.path)
            .toLowerCase()
            .compareTo(p.basename(b.path).toLowerCase()),
      );

      // Determine if this is a Java source folder
      final isJavaFolder = folderName == 'java' || dir.path.endsWith('java');
      final isResourcesFolder =
          folderName == 'resources' || dir.path.endsWith('resources');

      // If this is a java folder, show packages
      if (isJavaFolder) {
        return _packageSection(context, folderName, dir);
      }

      // If this is a resources folder, show resources
      if (isResourcesFolder) {
        return _resourceSection(context, dir);
      }

      // For other folders, build nested structure
      if (childDirs.isEmpty && childFiles.isEmpty) {
        return ExpansionTile(
          leading: const Icon(Icons.folder, color: Colors.blue),
          title: Text(
            folderName,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          children: const [ListTile(dense: true, title: Text('Empty folder'))],
        );
      }

      final children = <Widget>[];

      // Add nested directories
      for (final childDir in childDirs) {
        final dirName = p.basename(childDir.path);
        // Skip hidden directories
        if (dirName.startsWith('.')) continue;

        children.add(_buildNestedFolderTree(context, dirName, childDir));
      }

      // Add files
      for (final file in childFiles) {
        children.add(_buildFileTile(context, file));
      }

      return ExpansionTile(
        leading: const Icon(Icons.folder, color: Colors.blue),
        title: Text(
          folderName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            switch (value) {
              case 'import_file':
                _importFile(dir.path);
                break;
              case 'paste':
                if (_clipboardEntity != null) {
                  _pasteFile(context, dir.path);
                }
                break;
              case 'delete':
                _confirmDeleteFolder(context, dir);
                break;
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'import_file',
              child: Row(
                children: [
                  Icon(Icons.upload_file, size: 16, color: Colors.blue),
                  SizedBox(width: 8),
                  Text('Import File'),
                ],
              ),
            ),
            if (_clipboardEntity != null)
              PopupMenuItem(
                value: 'paste',
                child: Text(_isCut ? 'Cut & Paste' : 'Copy & Paste'),
              ),
            if (_clipboardEntity != null) const PopupMenuDivider(),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, size: 16, color: Colors.red),
                  SizedBox(width: 8),
                  Text('Delete'),
                ],
              ),
            ),
          ],
        ),
        children: children,
      );
    } catch (e) {
      return ListTile(
        leading: const Icon(Icons.error, color: Colors.red),
        title: Text(folderName),
        subtitle: Text('Error: $e'),
      );
    }
  }

  Widget _buildSrcExpansionTile(BuildContext context, Directory srcDir) {
    // Check if we have the standard Maven structure
    final srcMain = Directory(p.join(srcDir.path, 'main'));
    final srcTest = Directory(p.join(srcDir.path, 'test'));

    // Build nested structure for src
    final children = <Widget>[];

    // Add main folder if it exists
    if (srcMain.existsSync()) {
      final mainChildren = <Widget>[];

      final mainJava = Directory(p.join(srcMain.path, 'java'));
      final mainResources = Directory(p.join(srcMain.path, 'resources'));

      if (mainJava.existsSync()) {
        mainChildren.add(_packageSection(context, 'java', mainJava));
      }
      if (mainResources.existsSync()) {
        mainChildren.add(_resourceSection(context, mainResources));
      }

      // Add any other directories in main
      try {
        for (var entity in srcMain.listSync(recursive: false)) {
          if (entity is Directory) {
            final dirName = p.basename(entity.path);
            if (dirName != 'java' && dirName != 'resources') {
              mainChildren.add(
                _buildNestedFolderTree(context, dirName, entity),
              );
            }
          }
        }
      } catch (_) {}

      if (mainChildren.isNotEmpty) {
        children.add(
          ExpansionTile(
            leading: const Icon(Icons.folder, color: Colors.blue),
            title: const Text(
              'main',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            children: mainChildren,
          ),
        );
      }
    }

    // Add test folder if it exists
    if (srcTest.existsSync()) {
      final testChildren = <Widget>[];

      final testJava = Directory(p.join(srcTest.path, 'java'));
      final testResources = Directory(p.join(srcTest.path, 'resources'));

      if (testJava.existsSync()) {
        testChildren.add(_packageSection(context, 'java', testJava));
      }
      if (testResources.existsSync()) {
        testChildren.add(_resourceSection(context, testResources));
      }

      // Add any other directories in test
      try {
        for (var entity in srcTest.listSync(recursive: false)) {
          if (entity is Directory) {
            final dirName = p.basename(entity.path);
            if (dirName != 'java' && dirName != 'resources') {
              testChildren.add(
                _buildNestedFolderTree(context, dirName, entity),
              );
            }
          }
        }
      } catch (_) {}

      if (testChildren.isNotEmpty) {
        children.add(
          ExpansionTile(
            leading: const Icon(Icons.folder, color: Colors.blue),
            title: const Text(
              'test',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            children: testChildren,
          ),
        );
      }
    }

    // If no standard structure found, show as generic folder with recursive display
    if (children.isEmpty) {
      return _buildNestedFolderTree(context, 'src', srcDir);
    }

    final tile = ExpansionTile(
      leading: const Icon(Icons.folder, color: Colors.blue),
      title: const Text('src', style: TextStyle(fontWeight: FontWeight.bold)),
      trailing: PopupMenuButton<String>(
        onSelected: (value) {
          switch (value) {
            case 'paste':
              if (_clipboardEntity != null) {
                _pasteFile(context, srcDir.path);
              }
              break;
          }
        },
        itemBuilder: (context) => [
          if (_clipboardEntity != null)
            PopupMenuItem(
              value: 'paste',
              child: Text(_isCut ? 'Cut & Paste' : 'Copy & Paste'),
            ),
        ],
      ),
      children: children,
    );
    return _buildDropTarget(
      context: context,
      targetPath: srcDir.path,
      isTopLevelResourceFolder: false,
      child: tile,
    );
  }

  void _copyEntity(FileSystemEntity entity, {bool cut = false}) {
    setState(() {
      _clipboardEntity = entity;
      _isCut = cut;
    });
  }

  void _handleCopy() {
    if (_editorFocusNode.hasFocus) {
      final text = _editorController.selection.textInside(
        _editorController.text,
      );
      if (text.isNotEmpty) {
        Clipboard.setData(ClipboardData(text: text));
      }
      return;
    }

    if (_selectedFile != null) {
      _copyEntity(_selectedFile!);
    } else if (_selectedFolderPath != null) {
      _copyEntity(Directory(_selectedFolderPath!));
    }
  }

  void _handleCut() {
    if (_selectedFile != null) {
      _copyEntity(_selectedFile!, cut: true);
    } else if (_selectedFolderPath != null) {
      _copyEntity(Directory(_selectedFolderPath!), cut: true);
    }
  }

  Future<void> _handlePaste() async {
    if (_editorFocusNode.hasFocus) {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (data?.text != null) {
        final text = data!.text!;
        final selection = _editorController.selection;
        final newText = _editorController.text.replaceRange(
          selection.start,
          selection.end,
          text,
        );
        _editorController.value = TextEditingValue(
          text: newText,
          selection: TextSelection.collapsed(
            offset: selection.start + text.length,
          ),
        );
      }
      return;
    }

    if (_selectedFolderPath != null) {
      _pasteFile(context, _selectedFolderPath!);
    } else if (_selectedFile != null) {
      _pasteFile(context, _selectedFile!.parent.path);
    } else {
      // Paste in project root if nothing selected
      _pasteFile(context, widget.directory.path);
    }
  }

  void _handleSelectAll() {
    if (_editorFocusNode.hasFocus) {
      _editorController.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _editorController.text.length,
      );
    }
  }

  void _handleDelete() {
    if (_selectedFile != null) {
      _confirmDeleteFile(context, _selectedFile!);
    } else if (_selectedFolderPath != null) {
      _confirmDeleteFolder(context, Directory(_selectedFolderPath!));
    }
  }

  void _handleRefresh() {
    setState(() {});
  }

  void _closeCurrentFile() {
    setState(() {
      _selectedFile = null;
      _editorController.text = '';
      _isExcelFile = false;
      _excelSheets = null;
      _selectedSheetName = null;
    });
  }

  void _closeAllFiles() {
    _closeCurrentFile();
  }

  void _renameCurrent() {
    if (_selectedFile != null) {
      _showRenameFileDialog(context, _selectedFile!);
    } else if (_selectedFolderPath != null) {
      _showRenamePackageDialog(context, Directory(_selectedFolderPath!));
    }
  }

  Future<void> _showRenameFileDialog(BuildContext context, File file) async {
    final TextEditingController controller = TextEditingController();
    final currentName = p.basename(file.path);
    controller.text = currentName;

    final res = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename File'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'New file name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );

    if (res == null || res.isEmpty || res == currentName) return;

    try {
      final newPath = p.join(file.parent.path, res);
      await file.rename(newPath);
      if (!mounted) return;
      setState(() {
        if (_selectedFile?.path == file.path) {
          _selectedFile = File(newPath);
        }
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('File renamed to: $res')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to rename file: $e')));
    }
  }

  void _deleteLine() {
    if (!_editorFocusNode.hasFocus) return;
    final text = _editorController.text;
    final selection = _editorController.selection;
    if (selection.start < 0) return;

    int start = text.lastIndexOf('\n', selection.start - 1);
    if (start == -1) {
      start = 0;
    } else {
      start++;
    }

    int end = text.indexOf('\n', selection.start);
    if (end == -1) {
      end = text.length;
    } else {
      end++;
    }

    final newText = text.replaceRange(start, end, '');
    _editorController.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: start),
    );
  }

  Future<void> _gotoLine() async {
    final controller = TextEditingController();
    final lineStr = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Go to Line'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(hintText: 'Enter line number'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('Go'),
          ),
        ],
      ),
    );

    if (lineStr != null && int.tryParse(lineStr) != null) {
      final line = int.parse(lineStr);
      final lines = _editorController.text.split('\n');
      if (line > 0 && line <= lines.length) {
        int offset = 0;
        for (int i = 0; i < line - 1; i++) {
          offset += lines[i].length + 1; // +1 for newline
        }
        _editorFocusNode.requestFocus();
        _editorController.selection = TextSelection.collapsed(offset: offset);
      }
    }
  }

  Future<void> _showGlobalSearchDialog() async {
    await showDialog(
      context: context,
      builder: (ctx) => _GlobalSearchDialog(
        projectDirectory: widget.directory,
        onResultSelected: (file, index) async {
          await _openFile(file);
          // Wait a bit for the editor to load content
          await Future.delayed(const Duration(milliseconds: 100));
          if (_editorController.text.length >= index) {
            _editorFocusNode.requestFocus();
            _editorController.selection = TextSelection.collapsed(
              offset: index,
            );
          }
        },
      ),
    );
  }

  Future<void> _showQuickSearchDialog() async {
    await showDialog(
      context: context,
      builder: (ctx) => _QuickSearchDialog(
        projectDirectory: widget.directory,
        onResultSelected: (file, index) async {
          await _openFile(file);
          // Wait a bit for the editor to load content
          await Future.delayed(const Duration(milliseconds: 100));
          if (_editorController.text.length >= index) {
            _editorFocusNode.requestFocus();
            _editorController.selection = TextSelection.collapsed(
              offset: index,
            );
          }
        },
      ),
    );
  }

  // Placeholders for unimplemented features
  void _runJavaApp() =>
      _navigateToConsole(MavenRunner.runMavenTestLive(widget.directory.path));

  void _runLastLaunched() {
    // This could be implemented by storing the last run configuration.
    // For now, just run the default.
    _runJavaApp();
  }

  void _debugAs() {
    final stream = _debuggerService.startDebugging(widget.directory.path);
    if (stream != null) {
      _navigateToConsole(stream);
    }
  }

  void _toggleBreakpoint() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Toggle Breakpoint (Not Implemented)')),
    );
  }

  void _stepOver() => _debuggerService.stepOver();

  void _stepInto() => _debuggerService.stepInto();

  void _stepReturn() => _debuggerService.stepReturn();

  void _resume() => _debuggerService.resume();

  void _suspend() => _debuggerService.suspend();

  void _terminate() => _debuggerService.terminate();

  void _disconnect() => _debuggerService.disconnect();

  void _goToDeclaration() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Go to Declaration')));
  }

  void _formatCode() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Format Code')));
  }

  void _organizeImports() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Organize Imports')));
  }

  void _contentAssist() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Content Assist')));
  }

  void _quickFix() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Quick Fix')));
  }

  void _commentLine() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Comment Line')));
  }

  // Help methods
  void _showWelcome() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Welcome'),
        content: const Text('Welcome to the application!'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showHelpContents() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const HelpScreen()),
    );
  }

  void _showSearchHelp() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('Search Help')));
  }

  void _showTips() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tips and Tricks'),
        content: const Text('Use Ctrl+Shift+R to open resources quickly.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _openProject() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Open Project')));
  }

  void _closeProject() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Close Project')));
  }

  void _buildAll() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Building all projects...')));
  }

  void _buildProject() {
    _navigateToConsole(
      _runLocalMavenCommand(widget.directory.path, ['compile']),
    );
  }

  void _buildWorkingSet() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Build Working Set')));
  }

  void _cleanProject() {
    _navigateToConsole(_runLocalMavenCommand(widget.directory.path, ['clean']));
  }

  void _toggleBuildAutomatically() {
    setState(() {
      _buildAutomatically = !_buildAutomatically;
    });
  }

  void _generateJavadoc() {
    _navigateToConsole(
      _runLocalMavenCommand(widget.directory.path, ['javadoc:javadoc']),
    );
  }

  void _updateMavenProject() {
    _navigateToConsole(
      _runLocalMavenCommand(widget.directory.path, [
        'clean',
        'install',
        '-U',
        '-DskipTests',
      ]),
    );
  }

  Stream<String> _runLocalMavenCommand(String projectPath, List<String> args) {
    final controller = StreamController<String>();
    final executable = Platform.isWindows ? 'mvn.cmd' : 'mvn';

    Process.start(
          executable,
          args,
          workingDirectory: projectPath,
          runInShell: true,
        )
        .then((process) {
          process.stdout
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .listen((line) => controller.add(line));
          process.stderr
              .transform(utf8.decoder)
              .transform(const LineSplitter())
              .listen((line) => controller.add('ERROR: $line'));
          process.exitCode.then((exitCode) {
            controller.add('Process exited with code $exitCode');
            controller.close();
          });
        })
        .catchError((e) {
          controller.add('Error starting process: $e');
          controller.close();
        });

    return controller.stream;
  }

  void _checkForUpdates() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Checking for updates...')));
  }

  void _installNewSoftware() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Install New Software...')));
  }

  void _openMarketplace() {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Eclipse Marketplace...')));
  }

  Future<void> _copyDirectory(Directory source, Directory destination) async {
    await destination.create(recursive: true);
    await for (final entity in source.list(recursive: false)) {
      final newPath = p.join(destination.path, p.basename(entity.path));
      if (entity is Directory) {
        await _copyDirectory(entity, Directory(newPath));
      } else if (entity is File) {
        await entity.copy(newPath);
      }
    }
  }

  Widget _buildMenuBar(BuildContext context) {
    return Container(
      color: const Color(0xFFF0F0F0),
      child: Row(
        children: [
          Expanded(
            child: MenuBar(
              style: MenuStyle(
                backgroundColor: WidgetStateProperty.all(Colors.transparent),
                elevation: WidgetStateProperty.all(0.0),
                padding: WidgetStateProperty.all(EdgeInsets.zero),
              ),
              children: [
                SubmenuButton(
                  menuChildren: [
                    SubmenuButton(
                      menuChildren: [
                        MenuItemButton(
                          onPressed: () => _showCreatePackageDialog(context),
                          leadingIcon: const Icon(
                            Icons.folder_special,
                            size: 16,
                            color: Colors.orange,
                          ),
                          child: const Text('Package'),
                        ),
                        MenuItemButton(
                          onPressed: () => _showCreateFileDialog(context),
                          leadingIcon: const Icon(
                            Icons.class_,
                            size: 16,
                            color: Colors.purple,
                          ),
                          child: const Text('Class'),
                        ),
                        MenuItemButton(
                          onPressed: () => _showCreateFileDialog(context),
                          leadingIcon: const Icon(
                            Icons.insert_drive_file,
                            size: 16,
                            color: Colors.blue,
                          ),
                          child: const Text('File'),
                        ),
                        MenuItemButton(
                          onPressed: () => _showCreateFolderDialog(context),
                          leadingIcon: const Icon(
                            Icons.create_new_folder,
                            size: 16,
                            color: Colors.orange,
                          ),
                          child: const Text('Folder'),
                        ),
                      ],
                      child: const Row(
                        children: [
                          Icon(Icons.add, size: 16, color: Colors.green),
                          SizedBox(width: 8),
                          Text('New \tAlt+Shift+N'),
                        ],
                      ),
                    ),
                    const Divider(),
                    MenuItemButton(
                      onPressed: () {
                        _closeCurrentFile();
                      },
                      leadingIcon: const Icon(
                        Icons.close,
                        size: 16,
                        color: Colors.red,
                      ),
                      child: const Text('Close Editor \tCtrl+W'),
                    ),
                    MenuItemButton(
                      onPressed: () {
                        _closeAllFiles();
                      },
                      leadingIcon: const Icon(
                        Icons.close_fullscreen,
                        size: 16,
                        color: Colors.red,
                      ),
                      child: const Text('Close All Editors \tCtrl+Shift+W'),
                    ),
                    const Divider(),
                    MenuItemButton(
                      onPressed: _saveCurrentFile,
                      leadingIcon: const Icon(
                        Icons.save,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: const Text('Save \tCtrl+S'),
                    ),
                    MenuItemButton(
                      onPressed: _saveCurrentFile,
                      leadingIcon: const Icon(
                        Icons.save_as,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: const Text('Save All \tCtrl+Shift+S'),
                    ),
                    const Divider(),
                    MenuItemButton(
                      onPressed: _handleRefresh,
                      leadingIcon: const Icon(
                        Icons.refresh,
                        size: 16,
                        color: Colors.green,
                      ),
                      child: const Text('Refresh \tF5'),
                    ),
                    const SubmenuButton(
                      menuChildren: [
                        MenuItemButton(
                          onPressed: null,
                          child: const Text('Windows (CRLF)'),
                        ),
                        MenuItemButton(
                          onPressed: null,
                          child: const Text('Unix (LF)'),
                        ),
                      ],
                      leadingIcon: const Icon(
                        Icons.swap_horiz,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: const Text('Convert Line Delimiters To'),
                    ),
                    const Divider(),
                    const MenuItemButton(
                      onPressed: null,
                      leadingIcon: Icon(
                        Icons.print,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('Print... \tCtrl+P'),
                    ),
                    MenuItemButton(
                      onPressed: () => _showExportDialog(context),
                      leadingIcon: const Icon(
                        Icons.file_download,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: const Text('Export...'),
                    ),
                    const Divider(),
                    MenuItemButton(
                      onPressed: () => _showProjectSettingsDialog(context),
                      leadingIcon: const Icon(
                        Icons.settings,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: const Text('Properties \tAlt+Enter'),
                    ),
                    const Divider(),
                    const SubmenuButton(
                      menuChildren: [],
                      leadingIcon: Icon(
                        Icons.workspaces,
                        size: 16,
                        color: Colors.purple,
                      ),
                      child: Text('Switch Workspace'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      leadingIcon: Icon(
                        Icons.restart_alt,
                        size: 16,
                        color: Colors.orange,
                      ),
                      child: Text('Restart'),
                    ),
                    const Divider(),
                    MenuItemButton(
                      onPressed: () => Navigator.of(context).pop(),
                      leadingIcon: const Icon(
                        Icons.exit_to_app,
                        size: 16,
                        color: Colors.red,
                      ),
                      child: const Text('Exit'),
                    ),
                  ],
                  child: const Text('File'),
                ),
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: _handleCut,
                      leadingIcon: const Icon(
                        Icons.content_cut,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: const Text('Cut'),
                    ),
                    MenuItemButton(
                      onPressed: _handleCopy,
                      leadingIcon: const Icon(
                        Icons.content_copy,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: const Text('Copy'),
                    ),
                    MenuItemButton(
                      onPressed: _handlePaste,
                      leadingIcon: const Icon(
                        Icons.content_paste,
                        size: 16,
                        color: Colors.orange,
                      ),
                      child: const Text('Paste'),
                    ),
                    MenuItemButton(
                      onPressed: _handleDelete,
                      leadingIcon: const Icon(
                        Icons.delete,
                        size: 16,
                        color: Colors.red,
                      ),
                      child: const Text('Delete'),
                    ),
                  ],
                  child: const Text('Edit'),
                ),
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: _selectedFile != null ? _goInto : null,
                      leadingIcon: const Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: Colors.green,
                      ),
                      child: Text('Go Into'),
                    ),
                    MenuItemButton(
                      onPressed: _openFromClipboard,
                      leadingIcon: const Icon(
                        Icons.content_paste_go,
                        size: 16,
                        color: Colors.orange,
                      ),
                      child: Text('Open from Clipboard \tCtrl+Shift+V'),
                    ),
                    MenuItemButton(
                      onPressed: _showOpenTypeDialog,
                      leadingIcon: Icon(
                        Icons.class_outlined,
                        size: 16,
                        color: Colors.purple,
                      ),
                      child: Text('Open Type... \tCtrl+Shift+T'),
                    ),
                    MenuItemButton(
                      onPressed: _showOpenResourceDialog,
                      leadingIcon: const Icon(
                        Icons.file_open,
                        size: 16,
                        color: Colors.amber,
                      ),
                      child: Text('Open Resource... \tCtrl+Shift+R'),
                    ),
                    const Divider(),
                    MenuItemButton(
                      onPressed: _navigateNextItem,
                      leadingIcon: const Icon(
                        Icons.navigate_next,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: Text('Next \tCtrl+.'),
                    ),
                    MenuItemButton(
                      onPressed: _navigatePreviousItem,
                      leadingIcon: const Icon(
                        Icons.navigate_before,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: Text('Previous \tCtrl+,'),
                    ),
                    MenuItemButton(
                      onPressed: _editHistoryIndex > 0
                          ? _navigatePreviousEditLocation
                          : null,
                      leadingIcon: const Icon(
                        Icons.history,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: Text('Previous Edit Location \tCtrl+Q'),
                    ),
                    MenuItemButton(
                      onPressed: _editHistoryIndex < _editHistory.length - 1
                          ? _navigateNextEditLocation
                          : null,
                      leadingIcon: const Icon(
                        Icons.history,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: Text('Next Edit Location \tCtrl+Alt+→'),
                    ),
                    MenuItemButton(
                      onPressed: _navigationIndex > 0 ? _navigateBack : null,
                      leadingIcon: const Icon(
                        Icons.arrow_back,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: Text('Back \tAlt+,'),
                    ),
                    MenuItemButton(
                      onPressed:
                          _navigationIndex < _navigationHistory.length - 1
                          ? _navigateForward
                          : null,
                      leadingIcon: const Icon(
                        Icons.arrow_forward,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: Text('Forward \tAlt+.'),
                    ),
                  ],
                  child: const Text('Navigate'),
                ),
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: _showGlobalSearchDialog,
                      leadingIcon: Icon(
                        Icons.search,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: Text('Search... \tCtrl+H'),
                    ),
                    MenuItemButton(
                      onPressed: _showGlobalSearchDialog,
                      leadingIcon: Icon(
                        Icons.file_present,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('File...'),
                    ),
                    const SubmenuButton(
                      menuChildren: [],
                      leadingIcon: Icon(
                        Icons.text_fields,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: Text('Text'),
                    ),
                    MenuItemButton(
                      onPressed: _showQuickSearchDialog,
                      leadingIcon: Icon(
                        Icons.find_in_page,
                        size: 16,
                        color: Colors.orange,
                      ),
                      child: Text('Quick Search... \tCtrl+Alt+Shift+L'),
                    ),
                  ],
                  child: const Text('Search'),
                ),
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: _openProject,
                      child: const Text('Open Project'),
                    ),
                    MenuItemButton(
                      onPressed: _closeProject,
                      child: const Text('Close Project'),
                    ),
                    const Divider(),
                    MenuItemButton(
                      onPressed: _buildAll,
                      child: const Text('Build All \tCtrl+B'),
                    ),
                    MenuItemButton(
                      onPressed: _buildProject,
                      child: const Text('Build Project'),
                    ),
                    MenuItemButton(
                      onPressed: _buildWorkingSet,
                      child: const Text('Build Working Set'),
                    ),
                    MenuItemButton(
                      onPressed: _cleanProject,
                      child: const Text('Clean...'),
                    ),
                    MenuItemButton(
                      onPressed: _toggleBuildAutomatically,
                      leadingIcon: _buildAutomatically
                          ? const Icon(Icons.check, size: 16)
                          : const SizedBox(width: 16),
                      child: const Text('Build Automatically'),
                    ),
                    const Divider(),
                    MenuItemButton(
                      onPressed: _generateJavadoc,
                      child: const Text('Generate Javadoc...'),
                    ),
                    const Divider(),
                    MenuItemButton(
                      onPressed: _updateMavenProject,
                      child: const Text('Update Maven Project... \tAlt+F5'),
                    ),
                    const Divider(),
                    MenuItemButton(
                      onPressed: () => _showProjectSettingsDialog(context),
                      leadingIcon: const Icon(
                        Icons.settings,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: const Text('Properties'),
                    ),
                    const Divider(),
                    const SubmenuButton(
                      menuChildren: [],
                      leadingIcon: Icon(
                        Icons.history,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('Run History'),
                    ),
                    SubmenuButton(
                      menuChildren: [
                        MenuItemButton(
                          onPressed: () {
                            final stream = _runTestNG(widget.directory.path);
                            if (stream != null) _navigateToConsole(stream);
                          },
                          leadingIcon: const Icon(
                            Icons.play_arrow,
                            size: 16,
                            color: Colors.green,
                          ),
                          child: const Text('TestNG Test'),
                        ),
                        MenuItemButton(
                          onPressed: () => _navigateToConsole(
                            MavenRunner.runMavenTestLive(widget.directory.path),
                          ),
                          leadingIcon: const Icon(
                            Icons.play_arrow,
                            size: 16,
                            color: Colors.green,
                          ),
                          child: const Text('Maven Test'),
                        ),
                        MenuItemButton(
                          onPressed: () => _navigateToConsole(
                            MavenRunner.runMavenTestLive(widget.directory.path),
                          ),
                          leadingIcon: const Icon(
                            Icons.play_arrow,
                            size: 16,
                            color: Colors.green,
                          ),
                          child: const Text('Run All'),
                        ),
                      ],
                      leadingIcon: const Icon(
                        Icons.play_arrow,
                        size: 16,
                        color: Colors.green,
                      ),
                      child: const Text('Run As'),
                    ),
                    MenuItemButton(
                      onPressed: () => _showRunConfigurationsDialog(context),
                      leadingIcon: const Icon(
                        Icons.settings_applications,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: const Text('Run Configurations...'),
                    ),
                    const Divider(),
                    const SubmenuButton(
                      menuChildren: [],
                      leadingIcon: Icon(
                        Icons.history,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('Debug History'),
                    ),
                    SubmenuButton(
                      menuChildren: [
                        MenuItemButton(
                          onPressed: _debugAs,
                          child: const Text('Maven Test'),
                        ),
                      ],
                      leadingIcon: Icon(
                        Icons.bug_report,
                        size: 16,
                        color: Colors.green,
                      ),
                      child: const Text('Debug As'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      leadingIcon: Icon(
                        Icons.settings_applications,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('Debug Configurations...'),
                    ),
                    const Divider(),
                    const SubmenuButton(
                      menuChildren: [],
                      leadingIcon: Icon(
                        Icons.history,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('Coverage History'),
                    ),
                    const SubmenuButton(
                      menuChildren: [],
                      leadingIcon: Icon(
                        Icons.analytics,
                        size: 16,
                        color: Colors.purple,
                      ),
                      child: Text('Coverage As'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      leadingIcon: Icon(
                        Icons.settings_applications,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('Coverage Configurations...'),
                    ),
                    const Divider(),
                    const SubmenuButton(
                      menuChildren: [],
                      child: Text('Breakpoint Types'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      leadingIcon: Icon(
                        Icons.radio_button_checked,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: Text('Toggle Breakpoint \tCtrl+Shift+B'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      child: Text('Toggle Line Breakpoint'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      child: Text('Toggle Watchpoint'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      leadingIcon: Icon(
                        Icons.not_interested,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('Skip All Breakpoints \tCtrl+Alt+B'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      leadingIcon: Icon(
                        Icons.delete_sweep,
                        size: 16,
                        color: Colors.red,
                      ),
                      child: Text('Remove All Breakpoints'),
                    ),
                    const Divider(),
                    const SubmenuButton(
                      menuChildren: [],
                      leadingIcon: Icon(
                        Icons.build,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('External Tools'),
                    ),
                    const Divider(),
                    const MenuItemButton(
                      onPressed: null,
                      child: Text('Launch the Web Services Explorer'),
                    ),
                  ],
                  child: const Text('Run'),
                ),
                SubmenuButton(
                  menuChildren: [
                    MenuItemButton(
                      onPressed: _showWelcome,
                      leadingIcon: const Icon(
                        Icons.waving_hand,
                        size: 16,
                        color: Colors.orange,
                      ),
                      child: const Text('Welcome'),
                    ),
                    MenuItemButton(
                      onPressed: _showHelpContents,
                      leadingIcon: const Icon(
                        Icons.help,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: const Text('Help Contents'),
                    ),
                    MenuItemButton(
                      onPressed: _showSearchHelp,
                      leadingIcon: const Icon(
                        Icons.search,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: const Text('Search'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      child: Text('Show Context Help'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      leadingIcon: Icon(
                        Icons.keyboard,
                        size: 16,
                        color: Colors.grey,
                      ),
                      child: Text('Show Active Keybindings... \tCtrl+Shift+L'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      child: Text('Tip of the Day'),
                    ),
                    MenuItemButton(
                      onPressed: _showTips,
                      child: const Text('Tips and Tricks...'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      leadingIcon: Icon(
                        Icons.bug_report,
                        size: 16,
                        color: Colors.red,
                      ),
                      child: Text('Report Bug or Enhancement...'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      child: Text('Cheat Sheets...'),
                    ),
                    const Divider(),
                    const MenuItemButton(
                      onPressed: null,
                      child: Text('Perform Setup Tasks...'),
                    ),
                    MenuItemButton(
                      onPressed: _checkForUpdates,
                      leadingIcon: const Icon(
                        Icons.update,
                        size: 16,
                        color: Colors.green,
                      ),
                      child: const Text('Check for Updates'),
                    ),
                    MenuItemButton(
                      onPressed: _installNewSoftware,
                      leadingIcon: const Icon(
                        Icons.download,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: const Text('Install New Software...'),
                    ),
                    MenuItemButton(
                      onPressed: _openMarketplace,
                      leadingIcon: const Icon(
                        Icons.shop,
                        size: 16,
                        color: Colors.purple,
                      ),
                      child: const Text('Eclipse Marketplace...'),
                    ),
                    const Divider(),
                    MenuItemButton(
                      onPressed: () {
                        showAboutDialog(
                          context: context,
                          applicationName: 'Desktop App',
                          applicationVersion: '1.0.0',
                        );
                      },
                      leadingIcon: const Icon(
                        Icons.info,
                        size: 16,
                        color: Colors.blue,
                      ),
                      child: const Text('About Eclipse IDE'),
                    ),
                    const Divider(),
                    const MenuItemButton(
                      onPressed: null,
                      child: Text('Report a Problem'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      child: Text('Sponsor'),
                    ),
                    const MenuItemButton(
                      onPressed: null,
                      child: Text('Contribute'),
                    ),
                  ],
                  child: const Text('Help'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final runningExecution = MavenRunner.currentExecution.value;
    final lastExecution = WorkspaceService.getLastExecutionForProject(
      widget.directory.path,
    );
    final hasPreviousExecution = lastExecution != null;

    final sep = Platform.pathSeparator;
    final pomFile = File('${widget.directory.path}${sep}pom.xml');
    final srcDir = Directory(p.join(widget.directory.path, 'src'));
    final targetDir = Directory(p.join(widget.directory.path, 'target'));
    final testOutputDir = Directory(
      p.join(widget.directory.path, 'test-output'),
    );
    final testResultsDir = Directory(
      p.join(widget.directory.path, 'TestResults'),
    );
    final testReportDir = Directory(
      p.join(widget.directory.path, 'testreport'),
    );

    // Find top-level 'Resource' or 'Resources' folders
    final List<Directory> topLevelResourceDirs = [];
    final List<Directory> otherDirs = [];
    final ignoredDirs = {
      'src',
      'target',
      'test-output',
      'testresults',
      'testreport',
      '.settings',
      '.git',
      '.idea',
      '.vscode',
      'bin',
    };

    try {
      for (var ent in Directory(
        widget.directory.path,
      ).listSync(followLinks: false)) {
        if (ent is Directory) {
          final name = p.basename(ent.path);
          if (name == 'Resources') {
            topLevelResourceDirs.add(ent);
          } else if (!ignoredDirs.contains(name.toLowerCase()) &&
              !name.startsWith('.')) {
            otherDirs.add(ent);
          }
        }
      }
      otherDirs.sort(
        (a, b) => p
            .basename(a.path)
            .toLowerCase()
            .compareTo(p.basename(b.path).toLowerCase()),
      );
    } catch (_) {
      // ignore
    }

    return CallbackShortcuts(
      bindings: {
        // Navigation
        const SingleActivator(
          LogicalKeyboardKey.keyT,
          control: true,
          shift: true,
        ): _showOpenTypeDialog,
        const SingleActivator(
          LogicalKeyboardKey.keyR,
          control: true,
          shift: true,
        ): _showOpenResourceDialog,
        const SingleActivator(LogicalKeyboardKey.period, control: true):
            _navigateNextItem,
        const SingleActivator(LogicalKeyboardKey.comma, control: true):
            _navigatePreviousItem,
        const SingleActivator(LogicalKeyboardKey.keyQ, control: true):
            _navigatePreviousEditLocation,
        const SingleActivator(LogicalKeyboardKey.keyH, control: true):
            _showGlobalSearchDialog,
        const SingleActivator(
          LogicalKeyboardKey.keyL,
          control: true,
          alt: true,
          shift: true,
        ): _showQuickSearchDialog,
        const SingleActivator(LogicalKeyboardKey.keyL, control: true):
            _gotoLine,
        const SingleActivator(
          LogicalKeyboardKey.arrowRight,
          control: true,
          alt: true,
        ): _navigateNextEditLocation,
        const SingleActivator(LogicalKeyboardKey.comma, alt: true):
            _navigateBack,
        const SingleActivator(LogicalKeyboardKey.period, alt: true):
            _navigateForward,
        const SingleActivator(LogicalKeyboardKey.f3): _goToDeclaration,

        // Editing
        const SingleActivator(LogicalKeyboardKey.keyC, control: true):
            _handleCopy,
        const SingleActivator(LogicalKeyboardKey.keyV, control: true):
            _handlePaste,
        const SingleActivator(LogicalKeyboardKey.keyA, control: true):
            _handleSelectAll,
        const SingleActivator(LogicalKeyboardKey.delete): _handleDelete,
        const SingleActivator(LogicalKeyboardKey.keyD, control: true):
            _deleteLine,
        const SingleActivator(LogicalKeyboardKey.keyR, alt: true, shift: true):
            _renameCurrent,
        const SingleActivator(
          LogicalKeyboardKey.keyF,
          control: true,
          shift: true,
        ): _formatCode,
        const SingleActivator(
          LogicalKeyboardKey.keyO,
          control: true,
          shift: true,
        ): _organizeImports,
        const SingleActivator(LogicalKeyboardKey.space, control: true):
            _contentAssist,
        const SingleActivator(LogicalKeyboardKey.digit1, control: true):
            _quickFix,
        const SingleActivator(LogicalKeyboardKey.slash, control: true):
            _commentLine,

        // File
        const SingleActivator(LogicalKeyboardKey.keyS, control: true):
            _saveCurrentFile,
        const SingleActivator(
          LogicalKeyboardKey.keyS,
          control: true,
          shift: true,
        ): _saveCurrentFile,
        const SingleActivator(LogicalKeyboardKey.keyW, control: true):
            _closeCurrentFile,
        const SingleActivator(
          LogicalKeyboardKey.keyW,
          control: true,
          shift: true,
        ): _closeAllFiles,
        const SingleActivator(LogicalKeyboardKey.f5): _handleRefresh,

        // Run/Debug
        const SingleActivator(LogicalKeyboardKey.f11, control: true):
            _runJavaApp,
        const SingleActivator(LogicalKeyboardKey.f11): _runLastLaunched,
        const SingleActivator(LogicalKeyboardKey.keyD, alt: true, shift: true):
            _debugAs,
        const SingleActivator(
          LogicalKeyboardKey.keyB,
          control: true,
          shift: true,
        ): _toggleBreakpoint,
        const SingleActivator(LogicalKeyboardKey.f6): _stepOver,
        const SingleActivator(LogicalKeyboardKey.f5): _stepInto,
        const SingleActivator(LogicalKeyboardKey.f7): _stepReturn,
        const SingleActivator(LogicalKeyboardKey.f8): _resume,
        const SingleActivator(LogicalKeyboardKey.keyB, control: true):
            _buildAll,
        const SingleActivator(LogicalKeyboardKey.f5, alt: true):
            _updateMavenProject,
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          appBar: AppBar(
            title: Text(widget.directory.uri.pathSegments.last),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh',
                onPressed: () {
                  setState(() {});
                },
              ),
              if (runningExecution != null &&
                  runningExecution.projectPath == widget.directory.path)
                TextButton.icon(
                  onPressed: () =>
                      _navigateToConsole(runningExecution.logStream),
                  icon: const Icon(
                    Icons.play_circle_outline,
                    color: Colors.green,
                  ),
                  label: const Text(
                    'View Live Execution',
                    style: TextStyle(color: Colors.white),
                  ),
                  style: TextButton.styleFrom(foregroundColor: Colors.white),
                ),
              if (runningExecution == null ||
                  runningExecution.projectPath != widget.directory.path)
                IconButton(
                  icon: const Icon(Icons.history),
                  tooltip: 'View Previous Log',
                  onPressed: hasPreviousExecution
                      ? () {
                          if (widget.onNavigateToFullScreen != null) {
                            widget.onNavigateToFullScreen!(
                              LiveExecutionScreen(
                                projectPath: widget.directory.path,
                                isHistoricalView: true,
                              ),
                              'Projects',
                            );
                          } else {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => LiveExecutionScreen(
                                  projectPath: widget.directory.path,
                                  isHistoricalView: true,
                                ),
                              ),
                            );
                          }
                        }
                      : null,
                ),
              IconButton(
                icon: const Icon(Icons.create_new_folder_outlined),
                tooltip: 'New Folder',
                onPressed: () => _showCreateFolderDialog(
                  context,
                  parentPath: _selectedFolderPath,
                ),
              ),
              IconButton(
                tooltip: 'Delete Selected',
                icon: const Icon(Icons.delete_outline),
                onPressed:
                    (_selectedFolderPath == null && _selectedFile == null)
                    ? null
                    : () {
                        if (_selectedFile != null) {
                          _confirmDeleteFile(context, _selectedFile!);
                        } else if (_selectedFolderPath != null) {
                          _confirmDeleteFolder(
                            context,
                            Directory(_selectedFolderPath!),
                          );
                        }
                      },
              ),
              TextButton(
                onPressed: () => _confirmDelete(context, widget.directory),
                child: const Text(
                  'Delete',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          body: Column(
            children: [
              _buildMenuBar(context),
              Expanded(
                child: Row(
                  children: [
                    // Left: filtered file tree view
                    Expanded(
                      flex: 2,
                      child: ListView(
                        children: [
                          if (srcDir.existsSync())
                            _buildSrcExpansionTile(context, srcDir),
                          ...topLevelResourceDirs.map(
                            (d) => _resourceSection(
                              context,
                              d,
                              isTopLevelResourceFolder: true,
                            ),
                          ),
                          ...otherDirs.map(
                            (d) => _genericFolderSection(
                              context,
                              p.basename(d.path),
                              d,
                            ),
                          ),
                          if (testResultsDir.existsSync())
                            _genericFolderSection(
                              context,
                              'TestResults',
                              testResultsDir,
                            ),
                          if (testOutputDir.existsSync())
                            _buildTestOutputSection(context, testOutputDir),
                          if (pomFile.existsSync()) _mavenDependencies(pomFile),
                          _testNgXmlSection(context, widget.directory),
                          if (pomFile.existsSync()) _pomTile(context, pomFile),
                        ],
                      ),
                    ),
                    // Right: editor pane
                    Expanded(
                      flex: 3,
                      child: Container(
                        decoration: const BoxDecoration(
                          border: Border(
                            left: BorderSide(color: Color(0xFFE0E0E0)),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Container(
                              color: const Color(0xFFF5F5F5),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      _selectedFile != null
                                          ? _selectedFile!.uri.pathSegments.last
                                          : 'No file selected',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  if (!_isExcelFile)
                                    TextButton(
                                      onPressed:
                                          _selectedFile == null || _savingFile
                                          ? null
                                          : _saveCurrentFile,
                                      child: _savingFile
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Text('Save'),
                                    ),
                                ],
                              ),
                            ),
                            const Divider(height: 1),
                            Expanded(
                              child: _selectedFile == null
                                  ? const Center(
                                      child: Text(
                                        'Select a file from the left to view/edit it here.',
                                        style: TextStyle(color: Colors.grey),
                                      ),
                                    )
                                  : _loadingFile
                                  ? const Center(
                                      child: CircularProgressIndicator(),
                                    )
                                  : _isExcelFile &&
                                        _excelSheets != null &&
                                        _selectedSheetName != null
                                  ? _buildExcelViewer()
                                  : Padding(
                                      padding: const EdgeInsets.all(8.0),
                                      child: GestureDetector(
                                        behavior: HitTestBehavior.opaque,
                                        onSecondaryTapDown: (details) {
                                          _showEditorContextMenu(
                                            context: context,
                                            position: details.globalPosition,
                                          );
                                        },
                                        child: TextField(
                                          controller: _editorController,
                                          focusNode: _editorFocusNode,
                                          maxLines: null,
                                          expands: true,
                                          keyboardType: TextInputType.multiline,
                                          // Disable the default desktop text context menu
                                          // so we can show an Eclipse-style menu instead.
                                          contextMenuBuilder:
                                              (context, editableTextState) {
                                                return const SizedBox.shrink();
                                              },
                                          decoration: const InputDecoration(
                                            border: OutlineInputBorder(),
                                            alignLabelWithHint: true,
                                          ),
                                        ),
                                      ),
                                    ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ================= PACKAGES =================
  Widget _packageSection(BuildContext context, String title, Directory root) {
    final Map<String, List<File>> packages = {};

    // First, collect packages with Java files
    for (var entity in root.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.java')) {
        final relative = entity.path.replaceFirst(
          root.path + Platform.pathSeparator,
          '',
        );

        final parts = relative.split(Platform.pathSeparator);

        final pkg = parts.length > 1
            ? parts.sublist(0, parts.length - 1).join('.')
            : '(default)';

        packages.putIfAbsent(pkg, () => []).add(entity);
      }
    }

    // Also collect empty package directories
    void collectEmptyPackages(Directory dir, String currentPath) {
      try {
        for (var entity in dir.listSync()) {
          if (entity is Directory) {
            final dirName = p.basename(entity.path);
            // Check if directory name is a valid package name (no dots, valid identifier)
            if (!dirName.contains('.') &&
                RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$').hasMatch(dirName)) {
              final fullPath = currentPath.isEmpty
                  ? dirName
                  : '$currentPath.$dirName';

              // Check if this package already exists with files
              if (!packages.containsKey(fullPath)) {
                // Check if directory has any Java files
                final hasJavaFiles = entity
                    .listSync(recursive: true)
                    .any((e) => e is File && e.path.endsWith('.java'));

                if (!hasJavaFiles) {
                  packages[fullPath] =
                      []; // Empty list for packages without files
                }
              }

              // Recursively check subdirectories
              collectEmptyPackages(entity, fullPath);
            }
          }
        }
      } catch (e) {
        // Ignore directories we can't read
      }
    }

    collectEmptyPackages(root, '');

    if (packages.isEmpty) {
      final tile = ExpansionTile(
        leading: const Icon(Icons.folder, color: Colors.amber),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            switch (value) {
              case 'create_package':
                _showCreatePackageDialog(context);
                break;
              case 'create_class':
                _showCreateFileDialog(context);
                break;
              case 'paste':
                if (_clipboardEntity != null) {
                  _pasteFile(context, root.path);
                }
                break;
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'create_package',
              child: Row(
                children: [
                  Icon(Icons.folder, size: 16, color: Colors.orange),
                  SizedBox(width: 8),
                  Text('New Package'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'create_class',
              child: Row(
                children: [
                  Icon(Icons.class_, size: 16, color: Colors.purple),
                  SizedBox(width: 8),
                  Text('New Class'),
                ],
              ),
            ),
            const PopupMenuDivider(),
            if (_clipboardEntity != null)
              PopupMenuItem(
                value: 'paste',
                child: Row(
                  children: [
                    const Icon(
                      Icons.content_paste,
                      size: 16,
                      color: Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    Text(_isCut ? 'Paste' : 'Paste'),
                  ],
                ),
              ),
          ],
        ),
        children: const [ListTile(dense: true, title: Text('Empty folder'))],
        onExpansionChanged: (expanded) {
          if (expanded) {
            setState(() => _selectedFolderPath = root.path);
          } else if (_selectedFolderPath == root.path) {
            setState(() => _selectedFolderPath = null);
          }
        },
      );
      return _buildDropTarget(
        context: context,
        targetPath: root.path,
        isTopLevelResourceFolder: false,
        child: tile,
      );
    }

    final tile = ExpansionTile(
      leading: const Icon(Icons.folder, color: Colors.amber),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      trailing: PopupMenuButton<String>(
        onSelected: (value) {
          switch (value) {
            case 'create_package':
              _showCreatePackageDialog(context);
              break;
            case 'create_class':
              _showCreateFileDialog(context);
              break;
            case 'paste':
              if (_clipboardEntity != null) {
                _pasteFile(context, root.path);
              }
              break;
            case 'delete':
              _confirmDeleteFolder(context, root);
              break;
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: 'create_package',
            child: Row(
              children: [
                Icon(Icons.folder, size: 16, color: Colors.orange),
                SizedBox(width: 8),
                Text('New Package'),
              ],
            ),
          ),
          const PopupMenuItem(
            value: 'create_class',
            child: Row(
              children: [
                Icon(Icons.class_, size: 16, color: Colors.purple),
                SizedBox(width: 8),
                Text('New Class'),
              ],
            ),
          ),
          const PopupMenuDivider(),
          if (_clipboardEntity != null)
            PopupMenuItem(
              value: 'paste',
              child: Row(
                children: [
                  const Icon(
                    Icons.content_paste,
                    size: 16,
                    color: Colors.orange,
                  ),
                  const SizedBox(width: 8),
                  Text(_isCut ? 'Paste' : 'Paste'),
                ],
              ),
            ),
          const PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete, size: 16, color: Colors.red),
                SizedBox(width: 8),
                Text('Delete'),
              ],
            ),
          ),
        ],
      ),
      onExpansionChanged: (expanded) {
        if (expanded) {
          setState(() => _selectedFolderPath = root.path);
        } else if (_selectedFolderPath == root.path) {
          setState(() => _selectedFolderPath = null);
        }
      },
      children: packages.entries.map((e) {
        final packageTile = ExpansionTile(
          leading: const Icon(Icons.inventory_2, color: Colors.blue),
          title: Text(e.key),
          trailing: PopupMenuButton<String>(
            onSelected: (value) {
              final packageDir = Directory(
                p.join(
                  root.path,
                  e.key.replaceAll('.', Platform.pathSeparator),
                ),
              );
              switch (value) {
                case 'create_file':
                  _showCreateFileInPackageDialog(context, packageDir);
                  break;
                case 'import_file':
                  _importFile(packageDir.path);
                  break;
                case 'copy':
                  _copyEntity(packageDir);
                  break;
                case 'rename':
                  _showRenamePackageDialog(context, packageDir);
                  break;
                case 'delete':
                  _confirmDeleteFolder(context, packageDir);
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'create_file',
                child: Row(
                  children: [
                    Icon(Icons.insert_drive_file, size: 16, color: Colors.blue),
                    SizedBox(width: 8),
                    Text('Create File'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'import_file',
                child: Row(
                  children: [
                    Icon(Icons.upload_file, size: 16, color: Colors.blue),
                    SizedBox(width: 8),
                    Text('Import File'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'copy',
                child: Row(
                  children: [
                    Icon(Icons.content_copy, size: 16, color: Colors.blue),
                    SizedBox(width: 8),
                    Text('Copy'),
                  ],
                ),
              ),
              const PopupMenuItem(
                value: 'rename',
                child: Row(
                  children: [
                    Icon(
                      Icons.drive_file_rename_outline,
                      size: 16,
                      color: Colors.blue,
                    ),
                    SizedBox(width: 8),
                    Text('Rename'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete, size: 16, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Delete'),
                  ],
                ),
              ),
            ],
          ),
          children: e.value.isEmpty
              ? const [ListTile(dense: true, title: Text('Empty package'))]
              : e.value.map((file) => _buildFileTile(context, file)).toList(),
        );
        return _buildDropTarget(
          context: context,
          targetPath: Directory(
            p.join(root.path, e.key.replaceAll('.', Platform.pathSeparator)),
          ).path,
          isTopLevelResourceFolder: false,
          child: packageTile,
        );
      }).toList(),
    );
    return _buildDropTarget(
      context: context,
      targetPath: root.path,
      isTopLevelResourceFolder: false,
      child: tile,
    );
  }

  // ================= RESOURCE SECTION =================
  Widget _resourceSection(
    BuildContext context,
    Directory resourceDir, {
    bool isTopLevelResourceFolder = false,
  }) {
    try {
      if (!resourceDir.existsSync()) return const SizedBox.shrink();

      final displayName = p.basename(resourceDir?.path ?? '');
      final files = resourceDir.listSync().whereType<File>().toList();

      // Sort files alphabetically
      files.sort(
        (a, b) => a.uri.pathSegments.last.toLowerCase().compareTo(
          b.uri.pathSegments.last.toLowerCase(),
        ),
      );

      final tile = ExpansionTile(
        leading: const Icon(Icons.folder_open, color: Colors.orange),
        title: Text(
          displayName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            switch (value) {
              case 'import_file':
                _importFilesToResourceFolder(context, resourceDir!.path);
                break;
              case 'paste':
                if (_clipboardEntity != null) {
                  _pasteFile(context, resourceDir!.path);
                }
                break;
              case 'delete':
                _confirmDeleteFolder(context, resourceDir);
                break;
            }
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'import_file',
              child: Row(
                children: [
                  Icon(Icons.upload_file, size: 16, color: Colors.blue),
                  SizedBox(width: 8),
                  Text('Import File'),
                ],
              ),
            ),
            if (_clipboardEntity != null)
              PopupMenuItem(
                value: 'paste',
                child: Row(
                  children: [
                    const Icon(
                      Icons.content_paste,
                      size: 16,
                      color: Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    Text(_isCut ? 'Paste' : 'Paste'),
                  ],
                ),
              ),
            const PopupMenuDivider(),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, size: 16, color: Colors.red),
                  SizedBox(width: 8),
                  Text('Delete'),
                ],
              ),
            ),
          ],
        ),
        onExpansionChanged: (expanded) {
          if (expanded) {
            setState(() => _selectedFolderPath = resourceDir!.path);
          } else if (_selectedFolderPath == resourceDir!.path) {
            setState(() => _selectedFolderPath = null);
          }
        },
        children: files.isEmpty
            ? const [ListTile(dense: true, title: Text('Empty folder'))]
            : files.map((file) => _buildFileTile(context, file)).toList(),
      );

      return _buildDropTarget(
        context: context,
        targetPath: resourceDir!.path,
        isTopLevelResourceFolder: isTopLevelResourceFolder,
        child: tile,
      );
    } catch (e) {
      return ListTile(
        dense: true,
        leading: const Icon(Icons.error, color: Colors.red),
        title: Text(p.basename(dir.path)),
        subtitle: Text('Error: $e'),
      );
    }
  }

  // ================= GENERIC FOLDER SECTION =================
  Widget _genericFolderSection(
    BuildContext context,
    String title,
    Directory dir,
  ) {
    try {
      if (!dir.existsSync()) return const SizedBox.shrink();

      final entities = dir.listSync(recursive: true);
      final files = entities.whereType<File>().toList();

      if (files.isEmpty) {
        final tile = ExpansionTile(
          leading: const Icon(Icons.folder, color: Colors.grey),
          title: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          trailing: PopupMenuButton<String>(
            onSelected: (value) {
              switch (value) {
                case 'import_file':
                  _importFile(dir.path);
                  break;
                case 'paste':
                  if (_clipboardEntity != null) {
                    _pasteFile(context, dir.path);
                  }
                  break;
                case 'delete':
                  _confirmDeleteFolder(context, dir);
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'import_file',
                child: Row(
                  children: [
                    Icon(Icons.upload_file, size: 16, color: Colors.blue),
                    SizedBox(width: 8),
                    Text('Import File'),
                  ],
                ),
              ),
              if (_clipboardEntity != null)
                PopupMenuItem(
                  value: 'paste',
                  child: Row(
                    children: [
                      const Icon(
                        Icons.content_paste,
                        size: 16,
                        color: Colors.orange,
                      ),
                      const SizedBox(width: 8),
                      Text(_isCut ? 'Paste' : 'Paste'),
                    ],
                  ),
                ),
              const PopupMenuItem(
                value: 'delete',
                child: Row(
                  children: [
                    Icon(Icons.delete, size: 16, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Delete'),
                  ],
                ),
              ),
            ],
          ),
          onExpansionChanged: (expanded) {
            if (expanded) {
              setState(() => _selectedFolderPath = dir.path);
            } else if (_selectedFolderPath == dir.path) {
              setState(() => _selectedFolderPath = null);
            }
          },
          children: const [ListTile(dense: true, title: Text('Empty folder'))],
        );
        return _buildDropTarget(
          context: context,
          targetPath: dir.path,
          isTopLevelResourceFolder: false,
          child: tile,
        );
      }

      // Sort files alphabetically
      files.sort(
        (a, b) => a.uri.pathSegments.last.toLowerCase().compareTo(
          b.uri.pathSegments.last.toLowerCase(),
        ),
      );

      final tile = ExpansionTile(
        leading: const Icon(Icons.folder, color: Colors.grey),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            switch (value) {
              case 'paste':
                if (_clipboardEntity != null) {
                  _pasteFile(context, dir.path);
                }
                break;
              case 'delete':
                _confirmDeleteFolder(context, dir);
                break;
            }
          },
          itemBuilder: (context) => [
            if (_clipboardEntity != null)
              PopupMenuItem(
                value: 'paste',
                child: Row(
                  children: [
                    const Icon(
                      Icons.content_paste,
                      size: 16,
                      color: Colors.orange,
                    ),
                    const SizedBox(width: 8),
                    Text(_isCut ? 'Paste' : 'Paste'),
                  ],
                ),
              ),
            const PopupMenuItem(
              value: 'delete',
              child: Row(
                children: [
                  Icon(Icons.delete, size: 16, color: Colors.red),
                  SizedBox(width: 8),
                  Text('Delete'),
                ],
              ),
            ),
          ],
        ),
        onExpansionChanged: (expanded) {
          if (expanded) {
            setState(() => _selectedFolderPath = dir.path);
          } else if (_selectedFolderPath == dir.path) {
            setState(() => _selectedFolderPath = null);
          }
        },
        children: files.map((file) => _buildFileTile(context, file)).toList(),
      );
      return _buildDropTarget(
        context: context,
        targetPath: dir.path,
        isTopLevelResourceFolder: false,
        child: tile,
      );
    } catch (e) {
      return ListTile(
        dense: true,
        leading: const Icon(Icons.error, color: Colors.red),
        title: Text(p.basename(resourceDir?.path ?? '')),
        subtitle: Text('Error: $e'),
      );
    }
  }

  // ================= DELETE FOLDER =================
  Future<void> _confirmDeleteFolder(BuildContext context, Directory dir) async {
    final name = p.basename(dir.path);
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('Delete "$name"'),
        content: const Text(
          'Do you want to delete this folder and all its contents?',
        ),
        actions: [
          TextButton(
            child: const Text('Cancel'),
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                if (await dir.exists()) {
                  await dir.delete(recursive: true);
                  debugPrint('Folder deleted: ${dir.path}');
                }
              } catch (e) {
                debugPrint('Folder delete failed: $e');
                if (mounted) {
                  showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Delete Failed'),
                      content: Text(e.toString()),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('OK'),
                        ),
                      ],
                    ),
                  );
                }
                return;
              }

              if (mounted) {
                setState(() => _selectedFolderPath = null);
              }
            },
          ),
        ],
      ),
    );
  }

  // ================= RENAME PACKAGE =================
  Future<void> _showRenamePackageDialog(
    BuildContext context,
    Directory packageDir,
  ) async {
    final TextEditingController controller = TextEditingController();
    final currentName = p.basename(packageDir.path);
    controller.text = currentName;

    final res = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Package'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'New package name'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Rename'),
          ),
        ],
      ),
    );

    if (res == null || res.isEmpty || res == currentName) return;

    // Validate new name
    if (!RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$').hasMatch(res)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Invalid package name')));
      return;
    }

    try {
      final newPath = p.join(p.dirname(packageDir.path), res);
      await packageDir.rename(newPath);
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Package renamed to: $res')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to rename package: $e')));
    }
  }

  // ================= CREATE FILE IN PACKAGE =================
  Future<void> _showCreateFileInPackageDialog(
    BuildContext context,
    Directory packageDir,
  ) async {
    final TextEditingController filenameController = TextEditingController();

    final res = await showDialog<bool?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Create File in Package'),
        content: SizedBox(
          width: 480,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: filenameController,
                decoration: const InputDecoration(
                  labelText: 'File name (e.g. MyClass.java)',
                  hintText: 'Include file extension',
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Create'),
          ),
        ],
      ),
    );

    if (res != true) return;

    final fileName = filenameController.text.trim();
    if (fileName.isEmpty) return;

    // Prevent path traversal or invalid names
    if (fileName.contains('/') || fileName.contains('\\')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('File name must not contain path separators'),
        ),
      );
      return;
    }

    // Get relative path from project root
    final projectRoot = widget.directory.path;
    final relativePath =
        packageDir.path.replaceFirst(projectRoot + Platform.pathSeparator, '') +
        Platform.pathSeparator +
        fileName;

    try {
      await createFileInProject(
        projectRoot,
        relativePath,
        contents: '',
        overwrite: true,
      );
      if (!mounted) return;
      setState(() {});
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('File created in package')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to create file: $e')));
    }
  }

  // ================= PASTE FILE =================
  Future<void> _pasteFile(BuildContext context, String targetDirPath) async {
    if (_clipboardEntity == null) {
      debugPrint('No file in clipboard to paste');
      return;
    }

    // Close editor if the file being pasted is currently open
    if (_selectedFile != null &&
        _clipboardEntity!.path == _selectedFile!.path) {
      debugPrint('Closing editor for file being moved');
      setState(() {
        _selectedFile = null;
        _editorController.text = '';
        _isExcelFile = false;
        _excelSheets = null;
        _selectedSheetName = null;
      });
    }

    final targetDir = Directory(targetDirPath);
    final fileName = p.basename(_clipboardEntity!.path);
    final targetPath = p.join(targetDirPath, fileName);

    debugPrint('Attempting to paste file: $fileName');
    debugPrint('Target path: $targetPath');

    // Ensure target file can be overwritten
    final targetFile = File(targetPath);
    if (await targetFile.exists()) {
      debugPrint('Target file exists, deleting it first');
      await targetFile.delete();
    }

    try {
      if (_isCut) {
        // Move file
        debugPrint('Moving file from ${_clipboardEntity!.path} to $targetPath');
        await _clipboardEntity!.rename(targetPath);
        debugPrint('File moved successfully');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File moved to ${targetDir.path}')),
        );
      } else {
        // Copy file
        debugPrint(
          'Copying file from ${_clipboardEntity!.path} to $targetPath',
        );
        if (_clipboardEntity is Directory) {
          await _copyDirectory(
            _clipboardEntity as Directory,
            Directory(targetPath),
          );
        } else if (_clipboardEntity is File) {
          await (_clipboardEntity as File).copy(targetPath);
        }
        debugPrint('File copied successfully');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('File copied to ${targetDir.path}')),
        );
      }

      // Clear clipboard after paste
      debugPrint('Clearing clipboard');
      setState(() {
        _clipboardEntity = null;
        _isCut = false;
      });

      // Refresh UI
      debugPrint('Refreshing UI');
      setState(() {});
    } catch (e) {
      debugPrint('Paste failed with error: $e');
      debugPrint('Error type: ${e.runtimeType}');
      debugPrint('Error message: ${e.toString()}');
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Paste Failed'),
          content: Text(e.toString()),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Paste failed: $e')));
    }
  }

  // ================= EXCEL VIEWER =================
  Widget _buildExcelViewer() {
    if (_excelSheets == null ||
        _selectedSheetName == null ||
        !_excelSheets!.containsKey(_selectedSheetName)) {
      return const Center(child: Text('No data to display'));
    }

    final sheetData = _excelSheets![_selectedSheetName!]!;
    if (sheetData.isEmpty) {
      return const Center(child: Text('No data to display'));
    }

    // Determine if the first row is a header. Assuming it is if there's more than one row.
    final hasHeader = sheetData.length > 1;
    final List<List<String>> displayData = hasHeader
        ? sheetData.skip(1).toList()
        : sheetData;
    final List<String> headerRow = hasHeader ? sheetData[0] : [];

    return Column(
      // Wrap with Column to add sheet selection
      children: [
        if (_excelSheets!.keys.length >
            1) // Only show dropdown if there's more than one sheet
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: DropdownButton<String>(
              value: _selectedSheetName,
              onChanged: (String? newValue) {
                setState(() {
                  _selectedSheetName = newValue;
                });
              },
              items: _excelSheets!.keys.map<DropdownMenuItem<String>>((
                String value,
              ) {
                return DropdownMenuItem<String>(
                  value: value,
                  child: Text(
                    value
                        .replaceAll(
                          '\u2610',
                          '^',
                        ) // Replace Ballot Box with caret
                        .replaceAll(
                          '\u25A1',
                          '^',
                        ), // Replace White Square with caret
                  ),
                );
              }).toList(),
            ),
          ),
        Expanded(
          // Wrap the existing content with Expanded
          child: Padding(
            padding: const EdgeInsets.all(8.0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SingleChildScrollView(
                scrollDirection: Axis.vertical,
                child: DataTable(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey.shade300, width: 1),
                  ),
                  headingRowColor: WidgetStateProperty.resolveWith<Color?>((
                    Set<WidgetState> states,
                  ) {
                    return Colors.grey.shade200; // Header background color
                  }),
                  columns: [
                    const DataColumn(
                      label: Text(
                        '#', // Label for the row number column
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    ...headerRow.asMap().entries.map((entry) {
                      return DataColumn(
                        label: Text(
                          entry.value.isEmpty
                              ? 'Column ${entry.key + 1}'
                              : entry.value,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      );
                    }),
                  ],
                  rows: displayData.asMap().entries.map((entry) {
                    int rowIndex =
                        entry.key +
                        (hasHeader ? 1 : 0) +
                        1; // +1 for 1-based indexing, +1 if header exists
                    List<String> row = entry.value;
                    return DataRow(
                      cells: [
                        DataCell(Text('$rowIndex')), // Row number cell
                        ...row.map((cell) {
                          return DataCell(
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8.0,
                                vertical: 4.0,
                              ),
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Colors.grey.shade300,
                                  width: 0.5,
                                ),
                              ),
                              child: Text(
                                cell
                                    .replaceAll(
                                      '\u2610',
                                      '^',
                                    ) // Replace Ballot Box with caret
                                    .replaceAll(
                                      '\u25A1',
                                      '^',
                                    ), // Replace White Square with caret
                              ),
                            ),
                          );
                        }),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFileTile(BuildContext context, File file) {
    final fileName = p.basename(file.path);
    final isSelected = _selectedFile?.path == file.path;

    return LongPressDraggable<String>(
      data: file.path,

      feedback: Material(
        elevation: 4,
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.blue.withOpacity(0.1),
            border: Border.all(color: Colors.blue, width: 2),
            borderRadius: BorderRadius.circular(4),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.drag_indicator, color: Colors.blue),
              const SizedBox(width: 8),
              Text(
                fileName,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.5,
        child: _buildFileTileBase(context, file, isSelected, false),
      ),
      child: _buildFileTileBase(context, file, isSelected, true),
    );
  }

  Widget _buildFileTileBase(
    BuildContext context,
    File file,
    bool isSelected,
    bool enabled,
  ) {
    final fileName = p.basename(file.path);
    return GestureDetector(
      onSecondaryTapDown: enabled
          ? (details) {
              _showInProjectContextMenu(
                context: context,
                position: details.globalPosition,
                file: file,
              );
            }
          : null,
      child: Container(
        color: isSelected ? Colors.blue.withOpacity(0.1) : null,
        child: ListTile(
          dense: true,
          selected: isSelected,
          enabled: enabled,
          title: Text(fileName),
          onTap: enabled
              ? () {
                  setState(() {
                    _selectedFile = file;
                    _selectedFolderPath = null;
                  });
                  _openFile(file);
                }
              : null,
          leading: enabled
              ? const Icon(Icons.drag_handle, size: 20, color: Colors.grey)
              : null,
        ),
      ),
    );
  }

  Future<void> _showInProjectContextMenu({
    required BuildContext context,
    required Offset position,
    required File file,
  }) async {
    await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx + 1,
        position.dy + 1,
      ),
      color: Colors.white,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(color: Colors.grey.shade400, width: 0.5),
      ),
      items: [
        PopupMenuItem<String>(
          value: 'execution_mode',
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: const SizedBox(
            width: 200,
            child: Row(
              children: [
                Icon(Icons.play_circle_outline, size: 16, color: Colors.green),
                SizedBox(width: 8),
                Text(
                  'Execution Mode',
                  style: TextStyle(fontSize: 13, color: Colors.black87),
                ),
                Spacer(),
                Icon(Icons.arrow_right, size: 16, color: Colors.grey),
              ],
            ),
          ),
        ),
        const PopupMenuDivider(height: 1),
        const PopupMenuItem<String>(
          value: 'refresh',
          height: 28,
          padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: SizedBox(
            width: 200,
            child: Row(
              children: [
                Icon(Icons.refresh, size: 16, color: Colors.green),
                SizedBox(width: 8),
                Text(
                  'Refresh',
                  style: TextStyle(fontSize: 13, color: Colors.black87),
                ),
              ],
            ),
          ),
        ),
      ],
    ).then((selected) {
      switch (selected) {
        case 'execution_mode':
          // Directly show RunOptionsDialog with all 4 execution modes
          _showExecutionModeDialog(context);
          break;
        case 'refresh':
          if (mounted) setState(() {});
          break;
      }
    });
  }

  Future<void> _openRunAsSubmenu(Offset basePosition) async {
    if (_openingRunAs) return;
    _openingRunAs = true;
    try {
      final action = await showMenu<String>(
        context: context,
        position: RelativeRect.fromLTRB(
          basePosition.dx + 200,
          basePosition.dy,
          basePosition.dx + 201,
          basePosition.dy + 1,
        ),
        color: Colors.white,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(2),
          side: BorderSide(color: Colors.grey.shade400, width: 0.5),
        ),
        items: const [
          PopupMenuItem<String>(
            value: 'testng_test',
            height: 28,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SizedBox(
              width: 180,
              child: Text(
                'TestNG Test',
                style: TextStyle(fontSize: 13, color: Colors.black87),
              ),
            ),
          ),
          PopupMenuItem<String>(
            value: 'maven_test',
            height: 28,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SizedBox(
              width: 180,
              child: Text(
                'Maven Test',
                style: TextStyle(fontSize: 13, color: Colors.black87),
              ),
            ),
          ),
          PopupMenuItem<String>(
            value: 'run_all',
            height: 28,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SizedBox(
              width: 180,
              child: Text(
                'Run All',
                style: TextStyle(fontSize: 13, color: Colors.black87),
              ),
            ),
          ),
        ],
      );

      if (action == null || !mounted) return;

      // close main menu
      Navigator.of(context).pop();

      switch (action) {
        case 'testng_test':
          final stream = _runTestNG(widget.directory.path);
          if (stream != null) _navigateToConsole(stream);
          break;
        case 'maven_test':
        case 'run_all':
          _navigateToConsole(
            MavenRunner.runMavenTestLive(widget.directory.path),
          );
          break;
      }
    } finally {
      _openingRunAs = false;
    }
  }

  Future<void> _openDebugAsSubmenu(Offset basePosition) async {
    if (_openingDebugAs) return;
    _openingDebugAs = true;
    try {
      final action = await showMenu<String>(
        context: context,
        position: RelativeRect.fromLTRB(
          basePosition.dx + 200,
          basePosition.dy + 28,
          basePosition.dx + 201,
          basePosition.dy + 29,
        ),
        color: Colors.white,
        elevation: 12,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(2),
          side: BorderSide(color: Colors.grey.shade400, width: 0.5),
        ),
        items: const [
          PopupMenuItem<String>(
            value: 'debug_test',
            height: 28,
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: SizedBox(
              width: 180,
              child: Text(
                'Debug Test',
                style: TextStyle(fontSize: 13, color: Colors.black87),
              ),
            ),
          ),
        ],
      );

      if (action == null || !mounted) return;

      // close main menu
      Navigator.of(context).pop();

      // For now, debug runs same as Maven test
      _navigateToConsole(MavenRunner.runMavenTestLive(widget.directory.path));
    } finally {
      _openingDebugAs = false;
    }
  }

  Future<void> _showExecutionModeDialog(BuildContext context) async {
    // Show RunOptionsDialog with all 4 execution modes to choose from
    debugPrint('DEBUG: Opening RunOptionsDialog with all execution modes');

    final options = await showDialog<RunOptions>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => RunOptionsDialog(
        runType: 'Execution Mode',
        projectPath: widget.directory.path,
      ),
    );

    debugPrint('DEBUG: RunOptionsDialog returned: $options');
    if (!mounted || options == null) return;

    // Run tests with selected options
    final stream = MavenRunner.runMavenTestLive(
      widget.directory.path,
      headless: options.isHeadless,
      parallel: options.isParallel,
      threadCount: options.parallelThreads,
      browser: options.browser,
    );
    _navigateToConsole(stream);
  }

  Future<void> _openTestCaseSubmenu(
    BuildContext context,
    Offset basePosition,
    List<String> testCases,
  ) async {
    final action = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        basePosition.dx + 400,
        basePosition.dy + 60,
        basePosition.dx + 401,
        basePosition.dy + 61,
      ),
      color: Colors.white,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(color: Colors.grey.shade400, width: 0.5),
      ),
      items: testCases.map((testCase) {
        return PopupMenuItem<String>(
          value: testCase,
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: SizedBox(
            width: 200,
            child: Text(
              testCase,
              style: const TextStyle(fontSize: 13, color: Colors.black87),
            ),
          ),
        );
      }).toList(),
    );

    if (action != null && mounted) {
      _runSelectedTestCase(action);
    }
  }

  Future<List<String>> _loadTestCasesFromXml() async {
    try {
      final testNgPath = p.join(widget.directory.path, 'testng.xml');
      final file = File(testNgPath);

      if (!await file.exists()) {
        return [];
      }

      final document = XmlDocument.parse(await file.readAsString());
      final tests = document
          .findAllElements('test')
          .map((node) => node.getAttribute('name'))
          .where((name) => name != null)
          .cast<String>()
          .toList();

      return tests;
    } catch (e) {
      print('Error loading test cases: $e');
      return [];
    }
  }

  void _runHeadlessExecution() {
    final stream = MavenRunner.runMavenTestLive(
      widget.directory.path,
      headless: true,
    );
    _navigateToConsole(stream);
  }

  void _runParallelExecution() {
    final stream = MavenRunner.runMavenTestLive(
      widget.directory.path,
      parallel: true,
      threadCount: 4,
    );
    _navigateToConsole(stream);
  }

  void _runSelectedTestCase(String testCaseName) {
    _findTestNgXmlAndRun(testCaseName);
  }

  Future<void> _findTestNgXmlAndRun(String testCaseName) async {
    try {
      final projectDir = Directory(widget.directory.path);
      final testNgFiles = projectDir
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => p.basename(f.path).toLowerCase() == 'testng.xml')
          .toList();

      if (testNgFiles.isNotEmpty) {
        final stream = MavenRunner.runTestNgXmlLive(
          widget.directory.path,
          testNgFiles.first.path,
        );
        _navigateToConsole(stream);
      } else {
        // Fallback to running all tests
        final stream = MavenRunner.runMavenTestLive(widget.directory.path);
        _navigateToConsole(stream);
      }
    } catch (e) {
      print('Error running selected test case: $e');
    }
  }

  Stream<String>? _runTestNG(String projectPath) {
    final projectDir = Directory(projectPath);
    if (!projectDir.existsSync()) return null;

    final testNgFiles = projectDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => p.basename(f.path).toLowerCase() == 'testng.xml')
        .toList();

    if (testNgFiles.isEmpty) {
      return MavenRunner.runMavenTestLive(projectPath);
    }

    return MavenRunner.runTestNgXmlLive(projectPath, testNgFiles.first.path);
  }

  void _navigateToConsole(Stream<String> stream) {
    // Use the callback if available for proper navigation tracking
    if (widget.onNavigateToFullScreen != null) {
      widget.onNavigateToFullScreen!(
        LiveExecutionScreen(
          logStream: stream,
          projectPath: widget.directory.path,
          onExecutionComplete: (_) {},
        ),
        'Projects',
      );
    } else {
      // Fallback to direct Navigator.push
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LiveExecutionScreen(
            logStream: stream,
            projectPath: widget.directory.path,
            onExecutionComplete: (_) {},
          ),
        ),
      ).then((_) {
        // Refresh when returning
        if (mounted) setState(() {});
      });
    }
  }

  void _showRunConfigurationsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Run Configurations'),
        content: Text(
          'Run configurations for "${p.basename(widget.directory.path)}".\n\nThis is a placeholder UI; wire it to your real configurations model when ready.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _showProjectSettingsDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Project Settings'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Project: ${p.basename(widget.directory.path)}'),
            const SizedBox(height: 8),
            Text('Path: ${widget.directory.path}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _showEditorContextMenu({
    required BuildContext context,
    required Offset position,
  }) async {
    await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx + 1,
        position.dy + 1,
      ),
      color: Colors.white,
      elevation: 12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(2),
        side: BorderSide(color: Colors.grey.shade400, width: 0.5),
      ),
      items: [
        PopupMenuItem<String>(
          value: 'execute',
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: const SizedBox(
            width: 200,
            child: Row(
              children: [
                Icon(Icons.play_circle_outline, size: 16, color: Colors.green),
                SizedBox(width: 8),
                Text(
                  'Execution Mode...',
                  style: TextStyle(fontSize: 13, color: Colors.black87),
                ),
              ],
            ),
          ),
          onTap: () => _showExecutionDialog(context, widget.directory),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem<String>(
          value: 'run_configurations',
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: const SizedBox(
            width: 200,
            child: Row(
              children: [
                Icon(
                  Icons.settings_applications,
                  size: 16,
                  color: Colors.black87,
                ),
                SizedBox(width: 8),
                Text(
                  'Run Configurations',
                  style: TextStyle(fontSize: 13, color: Colors.black87),
                ),
              ],
            ),
          ),
          onTap: () => _showRunConfigurationsDialog(context),
        ),
        PopupMenuItem<String>(
          value: 'project_settings',
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: const SizedBox(
            width: 200,
            child: Row(
              children: [
                Icon(Icons.settings, size: 16, color: Colors.black87),
                SizedBox(width: 8),
                Text(
                  'Project Settings',
                  style: TextStyle(fontSize: 13, color: Colors.black87),
                ),
              ],
            ),
          ),
          onTap: () => _showProjectSettingsDialog(context),
        ),
        const PopupMenuDivider(height: 1),
        PopupMenuItem<String>(
          value: 'refresh',
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: const SizedBox(
            width: 200,
            child: Row(
              children: [
                Icon(Icons.refresh, size: 16, color: Colors.black87),
                SizedBox(width: 8),
                Text(
                  'Refresh',
                  style: TextStyle(fontSize: 13, color: Colors.black87),
                ),
              ],
            ),
          ),
          onTap: () {
            if (mounted) setState(() {});
          },
        ),
      ],
    );
  }

  // ================= MAVEN DEPENDENCIES =================
  Widget _mavenDependencies(File pomFile) {
    final text = pomFile.readAsStringSync();
    final doc = XmlDocument.parse(text);
    final deps = doc.findAllElements('dependency').toList();

    if (deps.isEmpty) return const SizedBox.shrink();

    return ExpansionTile(
      leading: const Icon(Icons.layers, color: Colors.green),
      title: const Text(
        'Maven Dependencies',
        style: TextStyle(fontWeight: FontWeight.bold),
      ),
      children: deps.map((d) {
        final g = d.getElement('groupId')?.innerText ?? '';
        final a = d.getElement('artifactId')?.innerText ?? '';
        final v = d.getElement('version')?.innerText ?? '';

        return ListTile(
          dense: true,
          leading: const Icon(Icons.extension, size: 18),
          title: Text('$g:$a'),
          subtitle: v.isNotEmpty ? Text(v) : null,
        );
      }).toList(),
    );
  }

  // ================= pom.xml RUN =================
  Widget _pomTile(BuildContext context, File pomFile) {
    return ListTile(
      title: const Text('pom.xml'),
      trailing: ElevatedButton.icon(
        icon: const Icon(Icons.play_arrow),
        label: const Text('Run'),
        onPressed: () {
          final stream = MavenRunner.runMavenTestLive(pomFile.parent.path);

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => LiveExecutionScreen(
                logStream: stream,
                projectPath: pomFile.parent.path, // ✅ fixed
                onExecutionComplete: (_) {},
              ),
            ),
          );
        },
      ),
      onTap: () => _openFileInEditor(pomFile),
    );
  }

  // ================= TestNG =================
  Widget _testNgXmlSection(BuildContext context, Directory root) {
    final xmlFiles = root
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('testng.xml'))
        .toList();

    // Filter duplicates by relative path
    final seen = <String>{};
    final uniqueXmlFiles = <File>[];
    for (final file in xmlFiles) {
      final relPath = p.relative(file.path, from: root.path);
      if (!seen.contains(relPath)) {
        uniqueXmlFiles.add(file);
        seen.add(relPath);
      }
    }

    if (uniqueXmlFiles.isEmpty) return const SizedBox.shrink();

    return ExpansionTile(
      leading: const Icon(Icons.rule, color: Colors.deepPurple),
      title: const Text('TestNG Suites'),
      children: uniqueXmlFiles.map((file) {
        return ListTile(
          title: Text(file.uri.pathSegments.last),
          trailing: IconButton(
            icon: const Icon(Icons.play_arrow),
            tooltip: 'Run TestNG Suite',
            onPressed: () {
              final stream = MavenRunner.runTestNgXmlLive(root.path, file.path);

              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => LiveExecutionScreen(
                    logStream: stream,
                    projectPath: root.path,
                    onExecutionComplete: (_) {},
                  ),
                ),
              );
            },
          ),
          onTap: () => _openFileInEditor(file),
        );
      }).toList(),
    );
  }

  // ================= REPORTS SECTION =================
  Widget _buildReportsSection(BuildContext context, Directory reportDir) {
    try {
      if (!reportDir.existsSync()) {
        return const SizedBox.shrink();
      }

      final entities = reportDir.listSync(recursive: true);
      final files = entities.whereType<File>().toList();

      if (files.isEmpty) {
        return const SizedBox.shrink();
      }

      // Sort files: index.html first, then others
      files.sort((a, b) {
        final aName = a.uri.pathSegments.last.toLowerCase();
        final bName = b.uri.pathSegments.last.toLowerCase();
        if (aName == 'index.html') return -1;
        if (bName == 'index.html') return 1;
        return aName.compareTo(bName);
      });

      return ExpansionTile(
        leading: const Icon(Icons.assessment, color: Colors.blueGrey),
        title: const Text(
          'Test Reports',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        children: [
          Builder(
            builder: (ctx) {
              final exec = WorkspaceService.getLastExecutionForProject(
                widget.directory.path,
              );
              if (exec == null) return const SizedBox.shrink();

              return ListTile(
                leading: const Icon(Icons.assessment, color: Colors.blue),
                title: const Text('Last Execution Report'),
                subtitle: Text(
                  'Total: ${exec.totalTests} • Passed: ${exec.passed} • Failed: ${exec.failed} • Skipped: ${exec.skipped}',
                  style: const TextStyle(fontSize: 12),
                ),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportsScreen(initialResult: exec),
                    ),
                  );
                },
              );
            },
          ),
          ...files.map((file) => _buildFileTile(context, file)),
        ],
      );
    } catch (e) {
      return const SizedBox.shrink();
    }
  }

  //============= delete project =====================//
  Future<void> _confirmDelete(
    BuildContext context,
    Directory projectDir,
  ) async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Project'),
        content: const Text(
          'Do you want to delete this project from disk as well?',
        ),
        actions: [
          TextButton(
            child: const Text('NO'),
            onPressed: () {
              Navigator.of(ctx).pop(); // close dialog
              Navigator.of(context).pop(); // UI only
            },
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('YES'),
            onPressed: () async {
              Navigator.of(ctx).pop(); // close dialog

              try {
                // 🔴 CRITICAL: ensure correct directory
                final dir = Directory(projectDir.path);

                if (await dir.exists()) {
                  await dir.delete(recursive: true);
                  debugPrint('Project deleted: ${dir.path}');
                } else {
                  debugPrint('Directory does not exist: ${dir.path}');
                }
              } catch (e) {
                debugPrint('Delete failed: $e');

                if (mounted) {
                  // Optional error popup
                  showDialog(
                    context: context,
                    builder: (_) => AlertDialog(
                      title: const Text('Delete Failed'),
                      content: Text(e.toString()),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('OK'),
                        ),
                      ],
                    ),
                  );
                }
                return;
              }

              if (mounted) {
                // close project screen after delete
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
    );
  }
}

// The stateful widget for our dialog
class ExecutionDialog extends StatefulWidget {
  final Directory projectDir;
  final Function(String testCase, String mode) onRunTest;

  const ExecutionDialog({
    super.key,
    required this.projectDir,
    required this.onRunTest,
  });

  @override
  State<ExecutionDialog> createState() => _ExecutionDialogState();
}

class _ExecutionDialogState extends State<ExecutionDialog> {
  String _executionMode = 'headless'; // Default execution mode
  List<String> _testCases = [];
  String? _selectedTestCase;
  bool _isLoading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTestCases();
  }

  Future<void> _loadTestCases() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });

    final testNgPath = p.join(widget.projectDir.path, 'testng.xml');
    final file = File(testNgPath);

    if (!await file.exists()) {
      if (mounted) {
        setState(() {
          _error = 'Error: testng.xml not found in project root.';
          _isLoading = false;
        });
      }
      return;
    }

    try {
      final document = XmlDocument.parse(await file.readAsString());
      final tests = document
          .findAllElements('test')
          .map((node) => node.getAttribute('name'))
          .where((name) => name != null)
          .cast<String>()
          .toList();

      if (mounted) {
        setState(() {
          _testCases = tests;
          if (_testCases.isNotEmpty) {
            _selectedTestCase = _testCases.first;
          }
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Error parsing testng.xml: $e';
          _isLoading = false;
        });
      }
    }
  }

  void _runTest() {
    if (_selectedTestCase == null) return;
    widget.onRunTest(_selectedTestCase!, _executionMode);
    Navigator.of(context).pop(); // Close the dialog
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      // Use a more standard padding for dialogs
      contentPadding: const EdgeInsets.fromLTRB(24.0, 20.0, 24.0, 0),
      title: const Text('Execution Mode'),
      content: SizedBox(
        // 1. Reduce popup width slightly
        width: 480,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
            ? Center(
                child: Text(_error!, style: const TextStyle(color: Colors.red)),
              )
            : ConstrainedBox(
                // 4. Make the Test Case list scrollable with a flexible height
                constraints: const BoxConstraints(maxHeight: 400),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Mode:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    // 2. Add proper spacing
                    const SizedBox(height: 8),
                    // 5. Improve radio button alignment using RadioListTile
                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('Headless'),
                            value: 'headless',
                            groupValue: _executionMode,
                            onChanged: (value) =>
                                setState(() => _executionMode = value!),
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('Parallel'),
                            value: 'parallel',
                            groupValue: _executionMode,
                            onChanged: (value) =>
                                setState(() => _executionMode = value!),
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                          ),
                        ),
                      ],
                    ),
                    // 3. Add a subtle divider line
                    const Divider(height: 24),
                    const Text(
                      'Test Case:',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    Expanded(child: _buildTestCaseList()),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          // 7. Ensure the "Run" button remains highlighted (green)
          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
          onPressed: (_selectedTestCase != null && !_isLoading)
              ? _runTest
              : null,
          child: const Text('Run'),
        ),
      ],
    );
  }

  Widget _buildTestCaseList() {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).dividerColor),
        borderRadius: BorderRadius.circular(4),
      ),
      child: _testCases.isEmpty
          ? const Center(child: Text('No test cases found.'))
          : ListView.builder(
              itemCount: _testCases.length,
              itemBuilder: (context, index) {
                final testCase = _testCases[index];
                return RadioListTile<String>(
                  title: Text(testCase),
                  value: testCase,
                  groupValue: _selectedTestCase,
                  onChanged: (value) =>
                      setState(() => _selectedTestCase = value),
                );
              },
            ),
    );
  }
}

class _OpenTypeDialog extends StatefulWidget {
  final Directory projectDirectory;
  final Function(File) onFileSelected;

  const _OpenTypeDialog({
    required this.projectDirectory,
    required this.onFileSelected,
  });

  @override
  State<_OpenTypeDialog> createState() => _OpenTypeDialogState();
}

class _OpenTypeDialogState extends State<_OpenTypeDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<File> _allJavaFiles = [];
  List<File> _filteredFiles = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadJavaFiles();
  }

  Future<void> _loadJavaFiles() async {
    final files = <File>[];
    await for (final entity in widget.projectDirectory.list(recursive: true)) {
      if (entity is File && entity.path.endsWith('.java')) {
        files.add(entity);
      }
    }
    if (mounted) {
      setState(() {
        _allJavaFiles = files;
        _filteredFiles = files;
        _isLoading = false;
      });
    }
  }

  void _filterFiles(String query) {
    if (query.isEmpty) {
      setState(() {
        _filteredFiles = _allJavaFiles;
      });
      return;
    }
    final lowerQuery = query.toLowerCase();
    setState(() {
      _filteredFiles = _allJavaFiles
          .where(
            (file) => p.basename(file.path).toLowerCase().contains(lowerQuery),
          )
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Open Type'),
      content: SizedBox(
        width: 600,
        height: 400,
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Enter type name...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: _filterFiles,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: _filteredFiles.length,
                      itemBuilder: (context, index) {
                        final file = _filteredFiles[index];
                        final relativePath = p.relative(
                          file.path,
                          from: widget.projectDirectory.path,
                        );
                        return ListTile(
                          title: Text(p.basename(file.path)),
                          subtitle: Text(relativePath),
                          onTap: () {
                            widget.onFileSelected(file);
                            Navigator.of(context).pop();
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _GlobalSearchDialog extends StatefulWidget {
  final Directory projectDirectory;
  final Function(File, int) onResultSelected;

  const _GlobalSearchDialog({
    required this.projectDirectory,
    required this.onResultSelected,
  });

  @override
  State<_GlobalSearchDialog> createState() => _GlobalSearchDialogState();
}

class _GlobalSearchDialogState extends State<_GlobalSearchDialog> {
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _filePatternController = TextEditingController(
    text: '*',
  );
  List<Map<String, dynamic>> _results = [];
  bool _isSearching = false;

  Future<void> _performSearch(String query) async {
    if (query.isEmpty) {
      setState(() => _results = []);
      return;
    }

    setState(() => _isSearching = true);
    final results = <Map<String, dynamic>>[];
    final lowerQuery = query.toLowerCase();

    try {
      int count = 0;
      await for (final entity in widget.projectDirectory.list(
        recursive: true,
      )) {
        if (count >= 50) break; // Limit results for quick search
        if (entity is File) {
          if (entity.path.endsWith('.class') || entity.path.endsWith('.jar')) {
            continue;
          }
          try {
            final content = await entity.readAsString();
            final index = content.toLowerCase().indexOf(lowerQuery);
            if (index != -1) {
              results.add({'file': entity, 'index': index, 'content': content});
              count++;
            }
          } catch (e) {
            // Ignore read errors (e.g. binary files)
          }
        }
      }
    } catch (e) {
      debugPrint('Search error: $e');
    }

    if (mounted) {
      setState(() {
        _results = results;
        _isSearching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: 600,
        height: 500,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Containing text...',
                  prefixIcon: Icon(Icons.search, size: 18),
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.all(10),
                ),
                onSubmitted: _performSearch,
              ),
            ),
            if (_isSearching) const LinearProgressIndicator(),
            Expanded(
              child: ListView.builder(
                itemCount: _results.length,
                itemBuilder: (context, index) {
                  final result = _results[index];
                  final file = result['file'] as File;
                  final matchIndex = result['index'] as int;
                  final relativePath = p.relative(
                    file.path,
                    from: widget.projectDirectory.path,
                  );
                  return ListTile(
                    title: Text(p.basename(file.path)),
                    subtitle: Text(relativePath),
                    onTap: () {
                      widget.onResultSelected(file, matchIndex);
                      Navigator.of(context).pop();
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickSearchDialog extends StatefulWidget {
  final Directory projectDirectory;
  final Function(File, int) onResultSelected;

  const _QuickSearchDialog({
    required this.projectDirectory,
    required this.onResultSelected,
  });

  @override
  State<_QuickSearchDialog> createState() => _QuickSearchDialogState();
}

class _QuickSearchDialogState extends State<_QuickSearchDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, dynamic>> _results = [];
  bool _isSearching = false;
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String query) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _performSearch(query);
    });
  }

  Future<void> _performSearch(String query) async {
    if (query.isEmpty) {
      if (mounted) setState(() => _results = []);
      return;
    }

    if (mounted) setState(() => _isSearching = true);
    final results = <Map<String, dynamic>>[];
    final lowerQuery = query.toLowerCase();

    try {
      int count = 0;
      await for (final entity in widget.projectDirectory.list(
        recursive: true,
      )) {
        if (count >= 50) break; // Limit results for quick search
        if (entity is File) {
          if (entity.path.endsWith('.class') || entity.path.endsWith('.jar')) {
            continue;
          }
          try {
            final content = await entity.readAsString();
            final index = content.toLowerCase().indexOf(lowerQuery);
            if (index != -1) {
              results.add({'file': entity, 'index': index, 'content': content});
              count++;
            }
          } catch (_) {}
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _results = results;
        _isSearching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      child: SizedBox(
        width: 600,
        height: 500,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TextField(
                controller: _searchController,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Quick Search (text in files)...',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                  isDense: true,
                  contentPadding: EdgeInsets.all(10),
                ),
                onChanged: _onSearchChanged,
              ),
            ),
            if (_isSearching) const LinearProgressIndicator(),
            Expanded(
              child: ListView.builder(
                itemCount: _results.length,
                itemBuilder: (context, index) {
                  final result = _results[index];
                  final file = result['file'] as File;
                  final matchIndex = result['index'] as int;
                  final relativePath = p.relative(
                    file.path,
                    from: widget.projectDirectory.path,
                  );
                  return ListTile(
                    title: Text(p.basename(file.path)),
                    subtitle: Text(relativePath),
                    onTap: () {
                      widget.onResultSelected(file, matchIndex);
                      Navigator.of(context).pop();
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArchiveFileExportDialog extends StatefulWidget {
  final Directory rootDirectory;

  const _ArchiveFileExportDialog({required this.rootDirectory});

  @override
  State<_ArchiveFileExportDialog> createState() =>
      _ArchiveFileExportDialogState();
}

class _ArchiveFileExportDialogState extends State<_ArchiveFileExportDialog> {
  final TextEditingController _destinationController = TextEditingController();
  String _format = 'zip'; // zip or tar
  bool _isExporting = false;

  Future<void> _browse() async {
    String? outputPath = await FilePicker.platform.saveFile(
      dialogTitle: 'Select archive destination',
      fileName: '${p.basename(widget.rootDirectory.path)}.$_format',
      type: FileType.custom,
      allowedExtensions: ['zip', 'tar'],
    );

    if (outputPath != null) {
      setState(() {
        _destinationController.text = outputPath;
        if (outputPath.toLowerCase().endsWith('.tar')) {
          _format = 'tar';
        } else if (outputPath.toLowerCase().endsWith('.zip')) {
          _format = 'zip';
        }
      });
    }
  }

  Future<void> _finish() async {
    if (_destinationController.text.isEmpty) return;

    setState(() => _isExporting = true);

    try {
      final outputPath = _destinationController.text;
      final sourceDir = widget.rootDirectory;

      if (_format == 'zip') {
        final encoder = ZipFileEncoder();
        encoder.create(outputPath);
        await encoder.addDirectory(sourceDir, includeDirName: true);
        encoder.close();
      } else {
        final encoder = TarFileEncoder();
        encoder.create(outputPath);
        await encoder.addDirectory(sourceDir, includeDirName: true);
        encoder.close();
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Exported to $outputPath')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Export failed: $e')));
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Archive File'),
      content: SizedBox(
        width: 500,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Export resources from: ${p.basename(widget.rootDirectory.path)}',
            ),
            const SizedBox(height: 16),
            const Text('To archive file:'),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _destinationController,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                      contentPadding: EdgeInsets.all(10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: _browse,
                  child: const Text('Browse...'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Options:'),
            RadioListTile<String>(
              title: const Text('Save in zip format'),
              value: 'zip',
              groupValue: _format,
              onChanged: (v) => setState(() => _format = v!),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
            RadioListTile<String>(
              title: const Text('Save in tar format'),
              value: 'tar',
              groupValue: _format,
              onChanged: (v) => setState(() => _format = v!),
              dense: true,
              contentPadding: EdgeInsets.zero,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: _isExporting || _destinationController.text.isEmpty
              ? null
              : _finish,
          child: _isExporting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Finish'),
        ),
      ],
    );
  }
}

class _OpenResourceDialog extends StatefulWidget {
  final Directory projectDirectory;
  final Function(File) onFileSelected;

  const _OpenResourceDialog({
    required this.projectDirectory,
    required this.onFileSelected,
  });

  @override
  State<_OpenResourceDialog> createState() => _OpenResourceDialogState();
}

class _OpenResourceDialogState extends State<_OpenResourceDialog> {
  final TextEditingController _searchController = TextEditingController();
  List<File> _allFiles = [];
  List<File> _filteredFiles = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadFiles();
  }

  Future<void> _loadFiles() async {
    final files = <File>[];
    try {
      await for (final entity in widget.projectDirectory.list(
        recursive: true,
      )) {
        if (entity is File) {
          files.add(entity);
        }
      }
    } catch (e) {
      debugPrint('Error loading resources: $e');
    }
    if (mounted) {
      setState(() {
        _allFiles = files;
        _filteredFiles = files;
        _isLoading = false;
      });
    }
  }

  void _filterFiles(String query) {
    if (query.isEmpty) {
      setState(() {
        _filteredFiles = _allFiles;
      });
      return;
    }
    final lowerQuery = query.toLowerCase();
    setState(() {
      _filteredFiles = _allFiles
          .where(
            (file) => p.basename(file.path).toLowerCase().contains(lowerQuery),
          )
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Open Resource'),
      content: SizedBox(
        width: 600,
        height: 400,
        child: Column(
          children: [
            TextField(
              controller: _searchController,
              autofocus: true,
              decoration: const InputDecoration(
                hintText: 'Enter file name...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: _filterFiles,
            ),
            const SizedBox(height: 16),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.builder(
                      itemCount: _filteredFiles.length,
                      itemBuilder: (context, index) {
                        final file = _filteredFiles[index];
                        final relativePath = p.relative(
                          file.path,
                          from: widget.projectDirectory.path,
                        );
                        return ListTile(
                          title: Text(p.basename(file.path)),
                          subtitle: Text(relativePath),
                          onTap: () {
                            widget.onFileSelected(file);
                            Navigator.of(context).pop();
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
      ],
    );
  }
}

class _ExportWizardDialog extends StatefulWidget {
  final VoidCallback onExportToFileSystem;
  final VoidCallback onExportToArchiveFile;

  const _ExportWizardDialog({
    required this.onExportToFileSystem,
    required this.onExportToArchiveFile,
  });

  @override
  State<_ExportWizardDialog> createState() => _ExportWizardDialogState();
}

class _ExportWizardDialogState extends State<_ExportWizardDialog> {
  String? _selectedOption;
  final TextEditingController _filterController = TextEditingController();

  final Map<String, List<String>> _options = {
    'General': ['Archive File', 'File System'],
  };

  @override
  Widget build(BuildContext context) {
    final filterText = _filterController.text.toLowerCase();
    final filteredOptions = <String, List<String>>{};

    _options.forEach((key, value) {
      if (key.toLowerCase().contains(filterText)) {
        filteredOptions[key] = value;
      } else {
        final matchingChildren = value
            .where((v) => v.toLowerCase().contains(filterText))
            .toList();
        if (matchingChildren.isNotEmpty) {
          filteredOptions[key] = matchingChildren;
        }
      }
    });

    return AlertDialog(
      title: const Text('Export'),
      content: SizedBox(
        width: 500,
        height: 400,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Select an export destination:'),
            const SizedBox(height: 8),
            TextField(
              controller: _filterController,
              decoration: const InputDecoration(
                hintText: 'type filter text',
                border: OutlineInputBorder(),
                isDense: true,
                contentPadding: EdgeInsets.all(8),
                prefixIcon: Icon(Icons.search, size: 18),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: ListView(
                  children: filteredOptions.entries.map((entry) {
                    return ExpansionTile(
                      key: PageStorageKey(entry.key),
                      initiallyExpanded: filterText.isNotEmpty,
                      leading: Icon(
                        Icons.folder,
                        size: 18,
                        color: Colors.amber.shade700,
                      ),
                      title: Text(
                        entry.key,
                        style: const TextStyle(fontSize: 14),
                      ),
                      children: entry.value.map((option) {
                        final isSelected = _selectedOption == option;
                        return ListTile(
                          visualDensity: VisualDensity.compact,
                          leading: const SizedBox(width: 12),
                          title: Row(
                            children: [
                              const Icon(
                                Icons.folder_open,
                                size: 16,
                                color: Colors.blue,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  option,
                                  style: const TextStyle(fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                          selected: isSelected,
                          selectedTileColor: const Color(0xFFCCE8FF),
                          onTap: () {
                            setState(() {
                              _selectedOption = option;
                            });
                          },
                        );
                      }).toList(),
                    );
                  }).toList(),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('< Back'),
        ),
        TextButton(
          onPressed: _selectedOption != null
              ? () {
                  Navigator.pop(context); // Close the wizard dialog first
                  if (_selectedOption == 'File System') {
                    widget.onExportToFileSystem();
                  } else if (_selectedOption == 'Archive File') {
                    widget.onExportToArchiveFile();
                  } else {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Export for "$_selectedOption" is not implemented yet.',
                        ),
                      ),
                    );
                  }
                }
              : null,
          child: const Text('Next >'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        const TextButton(onPressed: null, child: Text('Finish')),
      ],
    );
  }
}
