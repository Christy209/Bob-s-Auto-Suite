
class AdminUser {
  final String firstName;
  final String dob;
  final String email;
  final String username;
  final String password;

  AdminUser({
    required this.firstName,
    required this.dob,
    required this.email,
    required this.username,
    required this.password,
  });

  Map<String, dynamic> toJson() {
    return {
      'firstName': firstName,
      'dob': dob,
      'email': email,
      'username': username,
      'password': password,
    };
  }

  factory AdminUser.fromJson(Map<String, dynamic> json) {
    return AdminUser(
      firstName: json['firstName'] as String,
      dob: json['dob'] as String,
      email: json['email'] as String,
      username: json['username'] as String,
      password: json['password'] as String,
    );
  }
}
