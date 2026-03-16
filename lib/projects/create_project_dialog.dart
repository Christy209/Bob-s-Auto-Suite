import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'project_model.dart';
import '../core/utils/file_system_utils.dart';

class CreateProjectDialog extends StatefulWidget {
  final Function(Project) onCreate;

  const CreateProjectDialog({super.key, required this.onCreate});

  @override
  State<CreateProjectDialog> createState() => _CreateProjectDialogState();
}

class _CreateProjectDialogState extends State<CreateProjectDialog> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController locationController = TextEditingController();

  @override
  void dispose() {
    nameController.dispose();
    locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      child: Material(
        borderRadius: BorderRadius.circular(12),
        elevation: 8,
        child: Container(
          width: 500,
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'New Project',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                // Project Name
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(
                    labelText: 'Project Name',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                // Project Location
                TextField(
                  controller: locationController,
                  decoration: InputDecoration(
                    labelText: 'Project Location',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      onPressed: () async {
                        String? folderPath = await FilePicker.platform
                            .getDirectoryPath();
                        if (folderPath != null) {
                          locationController.text = folderPath;
                        }
                      },
                      icon: const Icon(Icons.folder),
                      tooltip: 'Browse for folder',
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                // Action buttons
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel'),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: () => _createProject(isSample: false),
                      child: const Text('Create'),
                    ),
                    const SizedBox(width: 12),
                    TextButton(
                      onPressed: () => _createProject(isSample: true),
                      child: const Text('Create Sample'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _createProject({bool isSample = false}) async {
    if (nameController.text.isEmpty || locationController.text.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Please fill all fields')));
      return;
    }

    final String baseName = nameController.text.trim();
    final String location = locationController.text.trim();
    final String projectName = isSample ? '${baseName}_sample' : baseName;

    try {
      // Use the utility to create a full Maven project structure.
      final String projectPath = await createProjectStructure(
        projectName,
        projectRootPath: location,
        createDefaultPackage:
            isSample, // Create sample files for sample project
        createSourceFolders: true,
      );

      final project = Project(
        name: projectName,
        path: projectPath,
        type: ProjectType.maven,
        createdAt: DateTime.now(),
      );

      if (!mounted) return;
      widget.onCreate(project);

      final message = isSample
          ? 'Sample project "$projectName" created'
          : 'Project "$projectName" created';

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));

      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to create project: $e')));
    }
  }
}
