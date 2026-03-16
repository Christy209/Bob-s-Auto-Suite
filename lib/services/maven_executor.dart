import 'dart:io';

class MavenExecutor {
  static Future<ProcessResult> runTests({
    required String projectPath,
  }) async {
    return await Process.run(
      'mvn',
      ['test'],
      workingDirectory: projectPath,
      runInShell: true,
    );
  }
}
