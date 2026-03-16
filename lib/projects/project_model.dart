enum ProjectType {
  maven,
  pipeline,
  codeless,
  blank,
  headless,
  headful,
}

class Project {
  final String name;
  final String path;
  final ProjectType type;
  final DateTime createdAt;

  Project({
    required this.name,
    required this.path,
    required this.type,
    required this.createdAt,
  });

  // ---- SAVE TO DISK ----
  Map<String, dynamic> toJson() => {
        'name': name,
        'path': path,
        'type': type.name, // 👈 enum → string
        'createdAt': createdAt.toIso8601String(),
      };

  // ---- LOAD FROM DISK ----
  factory Project.fromJson(Map<String, dynamic> json) {
    return Project(
      name: json['name'],
      path: json['path'],
      type: ProjectType.values.firstWhere(
        (e) => e.name == json['type'],
      ),
      createdAt: DateTime.parse(json['createdAt']),
    );
  }
}

