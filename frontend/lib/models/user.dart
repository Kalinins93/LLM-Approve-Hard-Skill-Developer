class AppUser {
  final String id;
  final String email;
  final String role;

  const AppUser({required this.id, required this.email, required this.role});

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        email: json['email'] as String,
        role: json['role'] as String,
      );

  bool get isAdmin => role == 'ADMIN';
}
