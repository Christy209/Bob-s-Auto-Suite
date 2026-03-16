import '../execution/models/run_configuration_template.dart';

class RunTemplateService {
  static const List<RunConfigurationTemplate> templates = [
    RunConfigurationTemplate(
      name: 'Maven Build',
      description: 'Clean and install the project using Maven',
      command: 'mvn',
      arguments: ['clean', 'install'],
    ),
    RunConfigurationTemplate(
      name: 'Maven Test',
      description: 'Run tests using Maven',
      command: 'mvn',
      arguments: ['test'],
    ),
    RunConfigurationTemplate(
      name: 'Java Application',
      description: 'Run a Java application (requires compiled classes)',
      command: 'java',
      arguments: ['-cp', 'target/classes', 'com.example.App'],
    ),
    RunConfigurationTemplate(
      name: 'Custom Command',
      description: 'Empty configuration for custom commands',
      command: '',
      arguments: [],
    ),
  ];
}
