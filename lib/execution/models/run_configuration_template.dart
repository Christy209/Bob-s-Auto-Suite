class RunConfigurationTemplate {
  final String name;
  final String description;
  final String command;
  final List<String> arguments;
  final Map<String, String> environment;

  const RunConfigurationTemplate({
    required this.name,
    required this.description,
    required this.command,
    this.arguments = const [],
    this.environment = const {},
  });
}
