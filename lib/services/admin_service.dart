import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import '../models/admin_user.dart';

class AdminService {
  static Future<File> _getAdminFile() async {
    final directory = await getApplicationDocumentsDirectory();
    return File('${directory.path}/admin_user.json');
  }

  static Future<bool> saveAdmin(AdminUser admin) async {
    try {
      final file = await _getAdminFile();
      final adminJson = jsonEncode(admin.toJson());
      await file.writeAsString(adminJson);
      return true;
    } catch (e) {
      // In a real app, you'd use a proper logger
      debugPrint('Error saving admin: $e');
      return false;
    }
  }

  static Future<bool> loginAdmin(String username, String password) async {
    try {
      final file = await _getAdminFile();
      if (!await file.exists()) {
        return false; // No admin user has been created.
      }

      final fileContents = await file.readAsString();
      if (fileContents.isEmpty) {
        return false; // File is empty for some reason.
      }

      final adminData = jsonDecode(fileContents) as Map<String, dynamic>;
      final storedAdmin = AdminUser.fromJson(adminData);

      // The critical validation step:
      // Check if both username and password match.
      if (storedAdmin.username == username &&
          storedAdmin.password == password) {
        return true; // Credentials are correct.
      } else {
        return false; // Credentials do not match.
      }
    } catch (e) {
      debugPrint('Error during admin login: $e');
      return false;
    }
  }

  static Future<bool> checkAdminExists() async {
    final file = await _getAdminFile();
    return await file.exists();
  }

  // Called from login_screen.dart - validates admin credentials
  static Future<bool> validateAdmin(String username, String password) async {
    return await loginAdmin(username, password);
  }

  // Called from login_screen.dart - deletes admin user
  static Future<bool> deleteAdmin() async {
    try {
      final file = await _getAdminFile();
      if (await file.exists()) {
        await file.delete();
        return true;
      }
      return false;
    } catch (e) {
      debugPrint('Error deleting admin: $e');
      return false;
    }
  }

  // Legacy method name for backward compatibility
  static Future<bool> adminExists() async {
    return await checkAdminExists();
  }
}
