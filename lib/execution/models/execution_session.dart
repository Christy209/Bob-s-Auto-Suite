import 'dart:async';

enum ExecutionStatus { running, success, failure, aborted }

class ExecutionSession {
  final Stream<String> logStream;
  final StreamController<ExecutionStatus> _statusController =
      StreamController<ExecutionStatus>.broadcast();

  ExecutionStatus _status = ExecutionStatus.running;
  ExecutionStatus get status => _status;

  Stream<ExecutionStatus> get statusStream => _statusController.stream;

  ExecutionSession({
    required this.logStream,
    ExecutionStatus initialStatus = ExecutionStatus.running,
  }) : _status = initialStatus;

  void setStatus(ExecutionStatus status) {
    _status = status;
    _statusController.add(status);
  }

  void abort() {
    setStatus(ExecutionStatus.aborted);
  }

  void dispose() {
    _statusController.close();
  }
}
