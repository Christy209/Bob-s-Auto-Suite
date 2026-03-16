import 'package:flutter/material.dart';
import '../models/test_run_status.dart';

class TestRunStatusService {
  static final ValueNotifier<TestRunStatus> status =
      ValueNotifier(TestRunStatus.idle);

  static void setRunning() => status.value = TestRunStatus.running;
  static void setSuccess() => status.value = TestRunStatus.success;
  static void setFailed() => status.value = TestRunStatus.failed;
  static void setAborted() => status.value = TestRunStatus.aborted;
}
