import 'package:flutter/material.dart';
import '../models/run_configuration.dart';
import '../../services/run_configuration_service.dart';
import '../execution/ui/template_selection_dialog.dart';
import '../execution/models/run_configuration_template.dart';

class RunConfigurationDialog extends StatefulWidget {
  final String projectPath;

  const RunConfigurationDialog({super.key, required this.projectPath});

  @override
  State<RunConfigurationDialog> createState() => _RunConfigurationDialogState();
}

class _RunConfigurationDialogState extends State<RunConfigurationDialog> {
  List<RunConfiguration> _configs = [];
  RunConfiguration? _selectedConfig;
  bool _isLoading = true;

  // Controllers
  final _nameController = TextEditingController();
  final _commandController = TextEditingController();
  final _argsController = TextEditingController();
  final _workDirController = TextEditingController();

  // Environment variables editing state
  List<MapEntry<TextEditingController, TextEditingController>> _envControllers =
      [];

  @override
  void initState() {
    super.initState();
    _loadConfigs();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _commandController.dispose();
    _argsController.dispose();
    _workDirController.dispose();
    for (var entry in _envControllers) {
      entry.key.dispose();
      entry.value.dispose();
    }
    super.dispose();
  }

  Future<void> _loadConfigs() async {
    final configs = await RunConfigurationService.loadConfigurations(
      widget.projectPath,
    );
    setState(() {
      _configs = configs;
      if (_configs.isNotEmpty) {
        _selectConfig(_configs.first);
      }
      _isLoading = false;
    });
  }

  void _selectConfig(RunConfiguration config) {
    _saveCurrentToMemory();

    // Dispose old env controllers
    for (var entry in _envControllers) {
      entry.key.dispose();
      entry.value.dispose();
    }

    setState(() {
      _selectedConfig = config;
      _nameController.text = config.name;
      _commandController.text = config.command;
      _argsController.text = config.arguments.join(' ');
      _workDirController.text = config.workingDirectory.isEmpty
          ? widget.projectPath
          : config.workingDirectory;

      // Setup env controllers
      _envControllers = config.environment.entries.map((e) {
        return MapEntry(
          TextEditingController(text: e.key),
          TextEditingController(text: e.value),
        );
      }).toList();
    });
  }

  void _saveCurrentToMemory() {
    if (_selectedConfig == null) return;
    final index = _configs.indexWhere((c) => c.id == _selectedConfig!.id);

    // Reconstruct env map
    final Map<String, String> env = {};
    for (var entry in _envControllers) {
      if (entry.key.text.isNotEmpty) {
        env[entry.key.text] = entry.value.text;
      }
    }

    if (index != -1) {
      _configs[index] = _selectedConfig!.copyWith(
        name: _nameController.text,
        command: _commandController.text,
        arguments: _argsController.text.split(' '),
        workingDirectory: _workDirController.text,
        environment: env,
      );
    }
  }

  Future<void> _saveToDisk() async {
    _saveCurrentToMemory();
    await RunConfigurationService.saveConfigurations(
      widget.projectPath,
      _configs,
    );
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Configurations saved')));
    }
  }

  void _addNew() async {
    _saveCurrentToMemory();

    // Show template selection
    final RunConfigurationTemplate? template =
        await showDialog<RunConfigurationTemplate>(
          context: context,
          builder: (context) => const TemplateSelectionDialog(),
        );

    if (template == null || !mounted) return;

    final newConfig = RunConfiguration(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: template.name == 'Custom Command'
          ? 'New Configuration'
          : template.name,
      command: template.command,
      arguments: List.from(template.arguments),
      workingDirectory: widget.projectPath,
      environment: Map.from(template.environment),
    );

    setState(() {
      _configs.add(newConfig);
      _selectConfig(newConfig);
    });
  }

  void _deleteCurrent() {
    if (_selectedConfig == null) return;
    setState(() {
      _configs.removeWhere((c) => c.id == _selectedConfig!.id);
      if (_configs.isNotEmpty) {
        _selectConfig(_configs.first);
      } else {
        _selectedConfig = null;
        _nameController.clear();
        _commandController.clear();
        _argsController.clear();
        _workDirController.clear();
        for (var entry in _envControllers) {
          entry.key.dispose();
          entry.value.dispose();
        }
        _envControllers = [];
      }
    });
  }

  void _duplicateConfig(RunConfiguration config) {
    _saveCurrentToMemory();
    final upToDateConfig = _configs.firstWhere((c) => c.id == config.id);
    final newConfig = upToDateConfig.duplicate();
    setState(() {
      _configs.add(newConfig);
      _selectConfig(newConfig);
    });
  }

  void _deleteConfig(RunConfiguration config) {
    setState(() {
      _configs.removeWhere((c) => c.id == config.id);
      if (_selectedConfig?.id == config.id) {
        if (_configs.isNotEmpty) {
          _selectConfig(_configs.first);
        } else {
          _selectedConfig = null;
          _nameController.clear();
          _commandController.clear();
          _argsController.clear();
          _workDirController.clear();
          for (var entry in _envControllers) {
            entry.key.dispose();
            entry.value.dispose();
          }
          _envControllers = [];
        }
      }
    });
  }

  void _toggleFavorite(RunConfiguration config) {
    _saveCurrentToMemory();
    final index = _configs.indexWhere((c) => c.id == config.id);
    if (index != -1) {
      final newConfig = _configs[index].copyWith(
        isFavorite: !_configs[index].isFavorite,
      );
      setState(() {
        _configs[index] = newConfig;
        if (_selectedConfig?.id == newConfig.id) {
          _selectedConfig = newConfig;
        }
      });
    }
  }

  void _showContextMenu(
    BuildContext context,
    Offset position,
    RunConfiguration config,
  ) {
    showMenu(
      context: context,
      position: RelativeRect.fromLTRB(
        position.dx,
        position.dy,
        position.dx,
        position.dy,
      ),
      items: [
        const PopupMenuItem(
          value: 'duplicate',
          child: Row(
            children: [
              Icon(Icons.copy, size: 18, color: Colors.grey),
              SizedBox(width: 8),
              Text('Duplicate', style: TextStyle(color: Colors.white)),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete, size: 18, color: Colors.red),
              SizedBox(width: 8),
              Text('Delete', style: TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ],
      color: const Color(0xFF252526),
    ).then((value) {
      if (value == 'duplicate') {
        _duplicateConfig(config);
      } else if (value == 'delete') {
        _deleteConfig(config);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final favorites = _configs.where((c) => c.isFavorite).toList();
    final others = _configs.where((c) => !c.isFavorite).toList();

    return Dialog(
      backgroundColor: const Color(0xFF1E1E1E),
      child: SizedBox(
        width: 900,
        height: 600,
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.all(16),
              color: const Color(0xFF252526),
              child: Row(
                children: [
                  const Text(
                    'Run Configurations',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.add, color: Colors.green),
                    onPressed: _addNew,
                    tooltip: 'Add New Configuration',
                  ),
                ],
              ),
            ),
            Expanded(
              child: _isLoading
                  ? const Center(child: CircularProgressIndicator())
                  : Row(
                      children: [
                        // Left: List
                        Container(
                          width: 250,
                          color: const Color(0xFF252526),
                          child: ListView(
                            children: [
                              if (favorites.isNotEmpty) ...[
                                const Padding(
                                  padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                                  child: Text(
                                    'FAVORITES',
                                    style: TextStyle(
                                      color: Colors.grey,
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                                ...favorites.map((c) => _buildConfigItem(c)),
                                const Divider(
                                  color: Colors.white10,
                                  height: 16,
                                ),
                              ],
                              const Padding(
                                padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
                                child: Text(
                                  'ALL CONFIGURATIONS',
                                  style: TextStyle(
                                    color: Colors.grey,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                              ...others.map((c) => _buildConfigItem(c)),
                            ],
                          ),
                        ),
                        // Right: Form
                        Expanded(
                          child: _selectedConfig == null
                              ? const Center(
                                  child: Text(
                                    'Select or create a configuration',
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                )
                              : SingleChildScrollView(
                                  padding: const EdgeInsets.all(24.0),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      _buildTextField('Name', _nameController),
                                      const SizedBox(height: 16),
                                      _buildTextField(
                                        'Command',
                                        _commandController,
                                      ),
                                      const SizedBox(height: 16),
                                      _buildTextField(
                                        'Arguments',
                                        _argsController,
                                      ),
                                      const SizedBox(height: 16),
                                      _buildTextField(
                                        'Working Directory',
                                        _workDirController,
                                      ),
                                      const SizedBox(height: 24),
                                      const Text(
                                        'Environment Variables',
                                        style: TextStyle(
                                          color: Colors.grey,
                                          fontSize: 12,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      ..._envControllers.map(
                                        (entry) => Padding(
                                          padding: const EdgeInsets.only(
                                            bottom: 8.0,
                                          ),
                                          child: Row(
                                            children: [
                                              Expanded(
                                                child: _buildTextField(
                                                  null,
                                                  entry.key,
                                                  hint: 'Key',
                                                ),
                                              ),
                                              const SizedBox(width: 8),
                                              Expanded(
                                                child: _buildTextField(
                                                  null,
                                                  entry.value,
                                                  hint: 'Value',
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.remove_circle_outline,
                                                  color: Colors.red,
                                                ),
                                                onPressed: () {
                                                  entry.key.dispose();
                                                  entry.value.dispose();
                                                  setState(() {
                                                    _envControllers.remove(
                                                      entry,
                                                    );
                                                  });
                                                },
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                      TextButton.icon(
                                        icon: const Icon(Icons.add),
                                        label: const Text('Add Variable'),
                                        onPressed: () {
                                          setState(() {
                                            _envControllers.add(
                                              MapEntry(
                                                TextEditingController(),
                                                TextEditingController(),
                                              ),
                                            );
                                          });
                                        },
                                      ),
                                      const SizedBox(height: 24),
                                      Align(
                                        alignment: Alignment.centerRight,
                                        child: TextButton.icon(
                                          icon: const Icon(
                                            Icons.delete,
                                            color: Colors.red,
                                          ),
                                          label: const Text(
                                            'Delete Configuration',
                                            style: TextStyle(color: Colors.red),
                                          ),
                                          onPressed: _deleteCurrent,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                        ),
                      ],
                    ),
            ),
            // Footer
            Container(
              padding: const EdgeInsets.all(16),
              color: const Color(0xFF252526),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _saveToDisk,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.grey[700],
                    ),
                    child: const Text('Save'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _selectedConfig == null
                        ? null
                        : () {
                            _saveToDisk();
                            Navigator.pop(context, _selectedConfig);
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                    ),
                    child: const Text('Run'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConfigItem(RunConfiguration config) {
    final isSelected = config.id == _selectedConfig?.id;
    return GestureDetector(
      onSecondaryTapDown: (details) =>
          _showContextMenu(context, details.globalPosition, config),
      child: ListTile(
        title: Text(config.name, style: const TextStyle(color: Colors.white)),
        selected: isSelected,
        selectedTileColor: const Color(0xFF37373D),
        onTap: () => _selectConfig(config),
        trailing: IconButton(
          icon: Icon(
            config.isFavorite ? Icons.star : Icons.star_border,
            color: config.isFavorite ? Colors.amber : Colors.grey,
          ),
          iconSize: 18,
          splashRadius: 20,
          onPressed: () => _toggleFavorite(config),
        ),
      ),
    );
  }

  Widget _buildTextField(
    String? label,
    TextEditingController controller, {
    String? hint,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (label != null) ...[
          Text(label, style: const TextStyle(color: Colors.grey, fontSize: 12)),
          const SizedBox(height: 4),
        ],
        TextField(
          controller: controller,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
            filled: true,
            fillColor: const Color(0xFF333333),
            border: const OutlineInputBorder(borderSide: BorderSide.none),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
          ),
        ),
      ],
    );
  }
}
