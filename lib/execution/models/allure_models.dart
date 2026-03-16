class AllureTestResult {
  final String uuid;
  final String name;
  final String status; // passed, failed, broken, skipped
  final String fullName;
  final int start;
  final int stop;
  final AllureStatusDetails? statusDetails;

  AllureTestResult({
    required this.uuid,
    required this.name,
    required this.status,
    required this.fullName,
    required this.start,
    required this.stop,
    this.statusDetails,
  });

  factory AllureTestResult.fromJson(Map<String, dynamic> json) {
    return AllureTestResult(
      uuid: json['uuid'] ?? '',
      name: json['name'] ?? 'Unknown Test',
      status: json['status'] ?? 'unknown',
      fullName: json['fullName'] ?? '',
      start: json['start'] ?? 0,
      stop: json['stop'] ?? 0,
      statusDetails: json['statusDetails'] != null
          ? AllureStatusDetails.fromJson(json['statusDetails'])
          : null,
    );
  }

  Duration get duration => Duration(milliseconds: stop - start);
}

class AllureStatusDetails {
  final String message;
  final String trace;

  AllureStatusDetails({required this.message, required this.trace});

  factory AllureStatusDetails.fromJson(Map<String, dynamic> json) {
    return AllureStatusDetails(
      message: json['message'] ?? '',
      trace: json['trace'] ?? '',
    );
  }
}
