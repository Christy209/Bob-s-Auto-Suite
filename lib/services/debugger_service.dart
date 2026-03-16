import 'dart:async';
import 'package:flutter/foundation.dart';
import 'maven_runner.dart';

enum DebuggerState { disconnected, running, paused }

class DebuggerService {
  // Singleton pattern
  DebuggerService._privateConstructor();
  static final DebuggerService instance = DebuggerService._privateConstructor();

  final ValueNotifier<DebuggerState> state = ValueNotifier(
    DebuggerState.disconnected,
  );

  Stream<String>? startDebugging(String projectPath) {
    if (state.value != DebuggerState.disconnected) {
      debugPrint("Debugger is already active.");
      return null;
    }
    debugPrint("Starting debugger for project: $projectPath");
    // In a real scenario, this would launch the process with debug flags.
    // For now, we'll just simulate it.
    final stream = MavenRunner.runMavenTestLive(projectPath, debug: true);
    state.value = DebuggerState.running;
    return stream;
  }

  void resume() {
    if (state.value == DebuggerState.paused) {
      debugPrint("Debugger: Resuming execution.");
      state.value = DebuggerState.running;
    }
  }

  void suspend() {
    if (state.value == DebuggerState.running) {
      debugPrint("Debugger: Suspending execution.");
      state.value = DebuggerState.paused;
    }
  }

  void stepOver() {
    if (state.value == DebuggerState.paused) {
      debugPrint("Debugger: Step Over.");
      // In a real debugger, you'd send a command and wait for the next pause.
      // For simulation, we can briefly go to running and back to paused.
      _simulateStep();
    }
  }

  void stepInto() {
    if (state.value == DebuggerState.paused) {
      debugPrint("Debugger: Step Into.");
      _simulateStep();
    }
  }

  void stepReturn() {
    if (state.value == DebuggerState.paused) {
      debugPrint("Debugger: Step Return.");
      _simulateStep();
    }
  }

  void terminate() {
    if (state.value != DebuggerState.disconnected) {
      debugPrint("Debugger: Terminating execution.");
      // This can also terminate the underlying process from MavenRunner
      MavenRunner.stop();
      state.value = DebuggerState.disconnected;
    }
  }

  void disconnect() {
    if (state.value != DebuggerState.disconnected) {
      debugPrint("Debugger: Disconnecting.");
      // This might just detach without killing the process in some debuggers.
      // For our simulation, we'll terminate.
      MavenRunner.stop();
      state.value = DebuggerState.disconnected;
    }
  }

  // Helper to simulate a step action
  void _simulateStep() {
    state.value = DebuggerState.running;
    Timer(const Duration(milliseconds: 200), () {
      if (state.value == DebuggerState.running) {
        state.value = DebuggerState.paused;
        debugPrint("Debugger: Paused after step.");
      }
    });
  }
}
