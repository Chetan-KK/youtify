class AuthUser {
  const AuthUser({
    required this.id,
    required this.email,
    required this.name,
    this.emailVerified = true,
    this.createdAt,
  });

  final String id;
  final String email;
  final String name;
  final bool emailVerified;
  final DateTime? createdAt;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'U';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory AuthUser.fromJson(Map<String, dynamic> json) => AuthUser(
    id: json['id'] as String? ?? '',
    email: json['email'] as String? ?? '',
    name: json['name'] as String? ?? 'Music lover',
    emailVerified: json['emailVerified'] as bool? ?? true,
    createdAt: json['createdAt'] is String
        ? DateTime.tryParse(json['createdAt'] as String)
        : null,
  );
}
