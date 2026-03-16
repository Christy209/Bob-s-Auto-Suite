class RunConfiguration {
  final String id;
  String name;
  String command;
  List<String> arguments;
  String workingDirectory;
  Map<String, String> environment;
  bool isFavorite;
  bool isHeadless; // Headless execution mode
  bool isParallel; // Parallel execution
  int parallelThreads; // Number of parallel threads (default 4)

  RunConfiguration({
    required this.id,
    required this.name,
    required this.command,
    this.arguments = const [],
    this.workingDirectory = '',
    this.environment = const {},
    this.isFavorite = false,
    this.isHeadless = false,
    this.isParallel = false,
    this.parallelThreads = 4,
  });

  factory RunConfiguration.empty() {
    return RunConfiguration(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: 'New Configuration',
      command: 'mvn',
      arguments: ['clean', 'install'],
      isFavorite: false,
      isHeadless: false,
      isParallel: false,
      parallelThreads: 4,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'command': command,
    'arguments': arguments,
    'workingDirectory': workingDirectory,
    'environment': environment,
    'isFavorite': isFavorite,
    'isHeadless': isHeadless,
    'isParallel': isParallel,
    'parallelThreads': parallelThreads,
  };

  factory RunConfiguration.fromJson(Map<String, dynamic> json) {
    return RunConfiguration(
      id: json['id'] ?? DateTime.now().millisecondsSinceEpoch.toString(),
      name: json['name'] ?? 'Untitled',
      command: json['command'] ?? '',
      arguments: List<String>.from(json['arguments'] ?? []),
      workingDirectory: json['workingDirectory'] ?? '',
      environment: Map<String, String>.from(json['environment'] ?? {}),
      isFavorite: json['isFavorite'] ?? false,
      isHeadless: json['isHeadless'] ?? false,
      isParallel: json['isParallel'] ?? false,
      parallelThreads: json['parallelThreads'] ?? 4,
    );
  }

  RunConfiguration copyWith({
    String? name,
    String? command,
    List<String>? arguments,
    String? workingDirectory,
    Map<String, String>? environment,
    bool? isFavorite,
    bool? isHeadless,
    bool? isParallel,
    int? parallelThreads,
  }) {
    return RunConfiguration(
      id: id,
      name: name ?? this.name,
      command: command ?? this.command,
      arguments: arguments ?? this.arguments,
      workingDirectory: workingDirectory ?? this.workingDirectory,
      environment: environment ?? this.environment,
      isFavorite: isFavorite ?? this.isFavorite,
      isHeadless: isHeadless ?? this.isHeadless,
      isParallel: isParallel ?? this.isParallel,
      parallelThreads: parallelThreads ?? this.parallelThreads,
    );
  }

  RunConfiguration duplicate() {
    return RunConfiguration(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: '$name (Copy)',
      command: command,
      arguments: List<String>.from(arguments),
      workingDirectory: workingDirectory,
      environment: Map<String, String>.from(environment),
      isFavorite: isFavorite,
      isHeadless: isHeadless,
      isParallel: isParallel,
      parallelThreads: parallelThreads,
    );
  }

  @override
  String toString() => '$name ($command)';
}
