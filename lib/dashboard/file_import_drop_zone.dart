import 'dart:io';
import 'package:flutter/material.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:cross_file/cross_file.dart';
import 'package:path/path.dart' as p;

/// A reusable widget that provides a styled drop zone for file imports,
/// supporting both drag-and-drop and manual file picking.
class FileImportDropZone extends StatefulWidget {
  /// A callback function that is triggered when new valid files are added.
  final Function(List<File> files) onFilesAdded;

  /// An optional callback for when a file's delete icon is pressed.
  final Function(File file)? onFileRemoved;

  /// The list of files to display. This should be managed by the parent widget.
  final List<File> currentFiles;

  /// The maximum number of files allowed. Defaults to 20.
  final int maxFiles;

  /// A list of allowed file extensions (without the dot). Defaults to ['xls', 'xlsx'].
  final List<String> allowedExtensions;

  const FileImportDropZone({
    super.key,
    required this.onFilesAdded,
    this.onFileRemoved,
    this.currentFiles = const [],
    this.maxFiles = 20,
    this.allowedExtensions = const ['xls', 'xlsx'],
  });

  @override
  State<FileImportDropZone> createState() => _FileImportDropZoneState();

}

class _FileImportDropZoneState extends State<FileImportDropZone> {
  bool _isDragging = false;

  /// Handles file selection via the native file picker dialog.
  Future<void> _pickFiles() async {
    FilePickerResult? result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: widget.allowedExtensions,
    );

    if (result != null) {
      final files = result.paths.whereType<String>().map((path) => File(path)).toList();
      _processFiles(files);
    }
  }

  /// Handles files dropped onto the widget.
  void _onDragDone(DropDoneDetails details) {
    final files = details.files.map((xfile) => File(xfile.path)).toList();
    _processFiles(files);
  }

  /// Validates files against extension and count limits, then calls the parent callback.
  void _processFiles(List<File> incomingFiles) {
    // 1. Filter for allowed extensions
    final validFiles = incomingFiles.where((file) {
      final extension = p.extension(file.path).toLowerCase().replaceAll('.', '');
      return widget.allowedExtensions.contains(extension);
    }).toList();

    if (validFiles.isEmpty && incomingFiles.isNotEmpty) {
      _showFeedback('No valid files. Allowed: ${widget.allowedExtensions.join(', ')}', isError: true);
      return;
    }

    // 2. Check against file limit
    final remainingSlots = widget.maxFiles - widget.currentFiles.length;
    if (remainingSlots <= 0) {
      _showFeedback('File limit of ${widget.maxFiles} reached.', isError: true);
      return;
    }

    // 3. Add only the files that fit
    final filesToAdd = validFiles.take(remainingSlots).toList();
    if (filesToAdd.length < validFiles.length) {
      _showFeedback('Limit reached. Only ${filesToAdd.length} of ${validFiles.length} files were added.', isError: true);
    }

    // 4. Trigger the parent callback
    if (filesToAdd.isNotEmpty) {
      widget.onFilesAdded(filesToAdd);
    }
  }

  void _showFeedback(String message, {bool isError = false}) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? Colors.orange : Colors.blue,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool canImport = widget.currentFiles.length < widget.maxFiles;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (canImport)
          DropTarget(
            onDragDone: _onDragDone,
            onDragEntered: (details) => setState(() => _isDragging = true),
            onDragExited: (details) => setState(() => _isDragging = false),
            child: InkWell(
              onTap: _pickFiles,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                height: 150,
                decoration: BoxDecoration(
                  color: _isDragging ? Colors.blue.withOpacity(0.05) : Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _isDragging ? Colors.blue : Colors.grey.shade300,
                    width: 2,
                  ),
                ),
                child: Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.cloud_upload_outlined,
                        size: 48,
                        color: _isDragging ? Colors.blue : Colors.grey.shade600,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _isDragging ? 'Drop Files to Import' : 'Drag & Drop Files Here',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: _isDragging ? Colors.blue : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'or click to browse',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 24),
        _buildFileList(),
      ],
    );
  }

  Widget _buildFileList() {
    if (widget.currentFiles.isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              'Imported Files',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Text(
              '${widget.currentFiles.length} / ${widget.maxFiles}',
              style: TextStyle(
                color: widget.currentFiles.length >= widget.maxFiles ? Colors.red : Colors.grey.shade700,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: widget.currentFiles.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (context, index) {
            final file = widget.currentFiles[index];
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  )
                ],
              ),
              child: ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.description_outlined, color: Colors.blue),
                ),
                title: Text(
                  p.basename(file.path),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: widget.onFileRemoved != null
                    ? IconButton(
                        icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                        tooltip: 'Remove File',
                        onPressed: () => widget.onFileRemoved!(file),
                      )
                    : null,
              ),
            );
          },
        ),
      ],
    );
  }
}
