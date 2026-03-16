import 'package:flutter/material.dart';
import 'project_model.dart';
import '../core/utils/file_system_utils.dart';

class CreateMavenProjectDialog extends StatefulWidget {
  final Function(Project) onCreate;
  final String projectName;
  final String projectLocation;

  const CreateMavenProjectDialog({
    super.key,
    required this.onCreate,
    required this.projectName,
    required this.projectLocation,
  });

  @override
  State<CreateMavenProjectDialog> createState() =>
      _CreateMavenProjectDialogState();
}

class _CreateMavenProjectDialogState extends State<CreateMavenProjectDialog> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController groupIdController = TextEditingController(
    text: 'com.example',
  );
  final TextEditingController artifactIdController = TextEditingController();

  @override
  void initState() {
    super.initState();
    artifactIdController.text = widget.projectName;
  }

  void _resetToDefaults() {
    setState(() {
      groupIdController.text = 'com.example';
      artifactIdController.text = widget.projectName;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Maven Project'),
      content: SingleChildScrollView(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: groupIdController,
                  decoration: const InputDecoration(
                    labelText: 'Group ID',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Group ID is required';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: artifactIdController,
                  decoration: const InputDecoration(
                    labelText: 'Artifact ID',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Artifact ID is required';
                    }
                    return null;
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _resetToDefaults,
          child: const Text('Reset to Defaults'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () async {
            if (!_formKey.currentState!.validate()) {
              return;
            }

            try {
              final projectPath = await createProjectStructure(
                artifactIdController.text,
                packageName: groupIdController.text,
                createDefaultPackage: true,
                createSourceFolders: true,
                createEclipseProjectFiles: true,
              );

              final project = Project(
                name: artifactIdController.text,
                path: projectPath,
                type: ProjectType.maven,
                createdAt: DateTime.now(),
              );

              widget.onCreate(project);
              Navigator.pop(context);

              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Maven project "${artifactIdController.text}" created successfully',
                  ),
                ),
              );
            } catch (e) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('Failed to create project: $e')),
              );
            }
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}
