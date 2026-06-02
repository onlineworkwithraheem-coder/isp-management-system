class User {
  final int? id;
  final String username;
  final String password;
  final String role;
  final String fullName;
  final String phone;

  const User({
    this.id,
    required this.username,
    required this.password,
    required this.role,
    required this.fullName,
    required this.phone,
  });

  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'] as int?,
      username: map['username'] as String,
      password: map['password'] as String,
      role: map['role'] as String,
      fullName: map['fullName'] as String,
      phone: map['phone'] as String,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      if (id != null) 'id': id,
      'username': username,
      'password': password,
      'role': role,
      'fullName': fullName,
      'phone': phone,
    };
  }
}
