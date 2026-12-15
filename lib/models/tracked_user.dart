import 'user.dart';

class TrackedUser {
  final int id;
  final String username;
  final String fullName;
  final String email;
  final String phone;
  final String role;
  final String image;
  final bool isActive;
  final String lastLoginAt;
  final String lastSeenAt;
  final int loginCount;
  final String createdAt;

  const TrackedUser({
    required this.id,
    required this.username,
    required this.fullName,
    required this.email,
    this.phone = '-',
    this.role = 'customer',
    this.image = '',
    this.isActive = true,
    this.lastLoginAt = '',
    this.lastSeenAt = '',
    this.loginCount = 0,
    this.createdAt = '',
  });

  bool get isAdmin => role.trim().toLowerCase() == 'admin';

  String get displayName {
    if (fullName.trim().isNotEmpty) return fullName.trim();
    if (username.trim().isNotEmpty) return username.trim();
    return email;
  }

  String get handle =>
      username.trim().isNotEmpty ? '@${username.trim()}' : email;

  TrackedUser copyWith({
    int? id,
    String? username,
    String? fullName,
    String? email,
    String? phone,
    String? role,
    String? image,
    bool? isActive,
    String? lastLoginAt,
    String? lastSeenAt,
    int? loginCount,
    String? createdAt,
  }) {
    return TrackedUser(
      id: id ?? this.id,
      username: username ?? this.username,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      image: image ?? this.image,
      isActive: isActive ?? this.isActive,
      lastLoginAt: lastLoginAt ?? this.lastLoginAt,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
      loginCount: loginCount ?? this.loginCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory TrackedUser.fromUser(
    User user, {
    String? lastLoginAt,
    String? lastSeenAt,
    int? loginCount,
    String? createdAt,
  }) {
    final now = DateTime.now().toUtc().toIso8601String();
    return TrackedUser(
      id: user.id,
      username: user.username,
      fullName: user.fullName,
      email: user.email,
      phone: user.phone,
      role: user.role,
      image: user.image,
      isActive: user.isActive,
      lastLoginAt: lastLoginAt ?? '',
      lastSeenAt: lastSeenAt ?? now,
      loginCount: loginCount ?? 0,
      createdAt: createdAt ?? now,
    );
  }

  factory TrackedUser.fromJson(Map<String, dynamic> json) {
    return TrackedUser(
      id: (json['id'] as num? ?? 0).toInt(),
      username: (json['username'] ?? '').toString(),
      fullName: (json['full_name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '-').toString(),
      role: (json['role'] ?? 'customer').toString(),
      image: (json['image'] ?? '').toString(),
      isActive: json['is_active'] as bool? ?? true,
      lastLoginAt: (json['last_login_at'] ?? '').toString(),
      lastSeenAt: (json['last_seen_at'] ?? '').toString(),
      loginCount: (json['login_count'] as num? ?? 0).toInt(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'full_name': fullName,
      'email': email,
      'phone': phone,
      'role': role,
      'image': image,
      'is_active': isActive,
      'last_login_at': lastLoginAt,
      'last_seen_at': lastSeenAt,
      'login_count': loginCount,
      'created_at': createdAt,
    };
  }
}
