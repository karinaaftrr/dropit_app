class User {
  final int id;
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final String image;
  final String phone;
  final String gender;
  final String birthDate;
  final int? age;
  final String role;
  final String address;

  User({
    required this.id,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.image,
    this.phone = '-',
    this.gender = '-',
    this.birthDate = '-',
    this.age,
    this.role = 'user',
    this.address = '-',
  });

  String get fullName => '$firstName $lastName'.trim();

  User copyWith({
    int? id,
    String? username,
    String? email,
    String? firstName,
    String? lastName,
    String? image,
    String? phone,
    String? gender,
    String? birthDate,
    int? age,
    String? role,
    String? address,
  }) {
    return User(
      id: id ?? this.id,
      username: username ?? this.username,
      email: email ?? this.email,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      image: image ?? this.image,
      phone: phone ?? this.phone,
      gender: gender ?? this.gender,
      birthDate: birthDate ?? this.birthDate,
      age: age ?? this.age,
      role: role ?? this.role,
      address: address ?? this.address,
    );
  }

  static String _parseAddress(dynamic rawAddress) {
    if (rawAddress is Map) {
      final parts = [
        rawAddress['address'],
        rawAddress['city'],
        rawAddress['state'],
        rawAddress['country'],
      ]
          .map((e) => (e ?? '').toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      return parts.isNotEmpty ? parts.join(', ') : '-';
    }
    if (rawAddress is String && rawAddress.trim().isNotEmpty) {
      return rawAddress.trim();
    }
    return '-';
  }

  static String _nonEmptyOrDash(dynamic value) {
    final text = (value ?? '').toString().trim();
    return text.isEmpty ? '-' : text;
  }

  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: (json['id'] as num? ?? 0).toInt(),
      username: (json['username'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      firstName: (json['firstName'] ?? '').toString(),
      lastName: (json['lastName'] ?? '').toString(),
      image: (json['image'] ?? '').toString(),
      phone: _nonEmptyOrDash(json['phone']),
      gender: _nonEmptyOrDash(json['gender']),
      birthDate: _nonEmptyOrDash(json['birthDate']),
      age: (json['age'] as num?)?.toInt(),
      role: (json['role'] ?? 'user').toString().trim().isEmpty
          ? 'user'
          : (json['role'] ?? 'user').toString(),
      address: _parseAddress(json['address']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'email': email,
      'firstName': firstName,
      'lastName': lastName,
      'image': image,
      'phone': phone,
      'gender': gender,
      'birthDate': birthDate,
      if (age != null) 'age': age,
      'role': role,
      'address': address,
    };
  }
}
