import 'dart:io';

class TestNgReader {
  static Future<List<String>> readTestCases(String xmlPath) async {
    final file = File(xmlPath);

    if (!await file.exists()) {
      return [];
    }

    final content = await file.readAsString();

    final regex = RegExp(r'class name="([^"]+)"');

    return regex
        .allMatches(content)
        .map((m) => m.group(1)!.split('.').last)
        .toList();
  }
}
