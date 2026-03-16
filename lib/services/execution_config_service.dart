import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

enum ExecutionMode { headless, normal }

/// Service to manage the Java ExecutionConfigServer lifecycle
/// and communicate execution configuration to the Java backend.
class ExecutionConfigService {
  static const String _apiBaseUrl = 'http://localhost:8080/api';
  static const int _healthCheckTimeoutSec = 3;
  static const int _maxStartRetries = 10;
  static const int _retryDelayMs = 500;

  static Process? _serverProcess;
  static bool _isStarting = false;
  static Completer<bool>? _startCompleter;

  /// Ensures the Java ExecutionConfigServer is running.
  /// Returns true if the server is healthy, false otherwise.
  static Future<bool> ensureServerRunning() async {
    if (await isServerHealthy()) {
      debugPrint(
        '[ExecutionConfigService] Server already running and healthy.',
      );
      return true;
    }

    if (_isStarting && _startCompleter != null) {
      return _startCompleter!.future;
    }

    _isStarting = true;
    _startCompleter = Completer<bool>();

    try {
      await _startServer();
      final isHealthy = await _waitForServerHealth();
      _startCompleter!.complete(isHealthy);
      return isHealthy;
    } catch (e) {
      debugPrint(
        '[ExecutionConfigService] ❌ Error ensuring server is running: $e',
      );
      _startCompleter!.complete(false);
      return false;
    } finally {
      _isStarting = false;
      _startCompleter = null;
    }
  }

  /// Starts the Java server process from the JAR file.
  static Future<void> _startServer() async {
    final serverJarPath = _findServerJar();
    if (serverJarPath == null) {
      throw Exception('ExecutionConfigServer.jar not found in project root.');
    }

    debugPrint('[ExecutionConfigService] Starting server from: $serverJarPath');
    _serverProcess = await Process.start('java', ['-jar', serverJarPath]);
    debugPrint(
      '[ExecutionConfigService] Server process started (PID: ${_serverProcess?.pid})',
    );

    // It's good practice to listen to the process's output for debugging.
    _serverProcess?.stdout.transform(utf8.decoder).listen((line) {
      debugPrint('[ConfigServer] $line');
    });
    _serverProcess?.stderr.transform(utf8.decoder).listen((line) {
      debugPrint('[ConfigServer ERROR] $line');
    });
  }

  /// Waits for the server to respond to health checks.
  static Future<bool> _waitForServerHealth() async {
    for (int i = 0; i < _maxStartRetries; i++) {
      if (await isServerHealthy()) {
        debugPrint(
          '[ExecutionConfigService] ✅ Server is healthy after ${i + 1} checks.',
        );
        return true;
      }
      await Future.delayed(const Duration(milliseconds: _retryDelayMs));
    }
    debugPrint(
      '[ExecutionConfigService] ❌ Server did not become healthy in time.',
    );
    return false;
  }

  /// Pings the server's health endpoint.
  static Future<bool> isServerHealthy() async {
    try {
      final response = await http
          .get(Uri.parse('$_apiBaseUrl/health'))
          .timeout(const Duration(seconds: _healthCheckTimeoutSec));
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Sets the execution configuration on the server.
  static Future<void> setConfig({
    required ExecutionMode mode,
    String? browser,
  }) async {
    try {
      // Treat the config server as optional: if it cannot be started or reached,
      // just log and rely on Maven -D system properties instead.
      if (!await ensureServerRunning()) {
        debugPrint(
          '[ExecutionConfigService] ⚠️ Execution server not available. '
          'Skipping remote config; Maven system properties will be used.',
        );
        return;
      }

      final config = {
        'mode': mode == ExecutionMode.headless ? 'headless' : 'normal',
        'browser': browser ?? 'chrome', // Default to chrome if not provided
      };

      debugPrint(
        '[ExecutionConfigService] Setting config: ${jsonEncode(config)}',
      );

      final response = await http
          .post(
            Uri.parse('$_apiBaseUrl/config'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(config),
          )
          .timeout(const Duration(seconds: 5));

      if (response.statusCode != 200) {
        throw Exception(
          'Failed to set config. Server responded with status ${response.statusCode}',
        );
      }
      debugPrint('[ExecutionConfigService] ✅ Config set successfully.');
    } catch (e) {
      debugPrint('[ExecutionConfigService] ❌ Error setting config: $e');
      // Do not rethrow; let the Maven run continue without the server.
    }
  }

  /// Stops the Java server process.
  static Future<void> stopServer() async {
    if (_serverProcess != null) {
      debugPrint(
        '[ExecutionConfigService] Stopping server (PID: ${_serverProcess!.pid})',
      );
      if (Platform.isWindows) {
        await Process.run('taskkill', [
          '/PID',
          _serverProcess!.pid.toString(),
          '/T',
          '/F',
        ]);
      } else {
        _serverProcess!.kill();
      }
      _serverProcess = null;
      debugPrint('[ExecutionConfigService] Server stopped.');
    }
  }

  /// Finds the ExecutionConfigServer.jar file.
  static String? _findServerJar() {
    // Assumes the JAR is in the root of the AutoSuite app directory
    final jarFile = File('ExecutionConfigServer.jar');
    if (jarFile.existsSync()) {
      return jarFile.absolute.path;
    }
    return null;
  }
}
