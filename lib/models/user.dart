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
  final String streetAddress;
  final String city;
  final String province;
  final String postalCode;
  final bool isActive;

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
    this.streetAddress = '',
    this.city = '',
    this.province = '',
    this.postalCode = '',
    this.isActive = true,
  });

  String get fullName => '$firstName $lastName'.trim();

  bool get isAdmin => role.trim().toLowerCase() == 'admin';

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
    String? streetAddress,
    String? city,
    String? province,
    String? postalCode,
    bool? isActive,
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
      streetAddress: streetAddress ?? this.streetAddress,
      city: city ?? this.city,
      province: province ?? this.province,
      postalCode: postalCode ?? this.postalCode,
      isActive: isActive ?? this.isActive,
    );
  }

  static String _parseAddress(
    dynamic rawAddress, {
    String city = '',
    String province = '',
    String postalCode = '',
  }) {
    if (rawAddress is Map) {
      final parts = [
        rawAddress['address'],
        rawAddress['city'],
        rawAddress['state'] ?? rawAddress['province'],
        rawAddress['country'],
      ]
          .map((e) => (e ?? '').toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      return parts.isNotEmpty ? parts.join(', ') : '-';
    }
    final parts = [
      if (rawAddress is String) rawAddress,
      city,
      province,
      postalCode,
    ]
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e != '-')
        .toList();
    return parts.isNotEmpty ? parts.join(', ') : '-';
  }

  static String _nonEmptyOrDash(dynamic value) {
    final text = (value ?? '').toString().trim();
    return text.isEmpty ? '-' : text;
  }

  static (String, String) _splitFullName(String fullName) {
    final trimmed = fullName.trim();
    if (trimmed.isEmpty) return ('', '');
    final parts = trimmed.split(RegExp(r'\s+'));
    final first = parts.first;
    final last = parts.length > 1 ? parts.sublist(1).join(' ') : '';
    return (first, last);
  }

  static String _resolveAvatarUrl(
    Map<String, dynamic> userJson,
    Map<String, dynamic>? profileJson,
  ) {
    final rawUrl = (profileJson?['avatar_url'] ??
            userJson['avatar_url'] ??
            userJson['image'] ??
            profileJson?['avatar'] ??
            userJson['avatar'] ??
            '')
        .toString()
        .trim();
    if (rawUrl.isEmpty) return '';
    if (rawUrl.startsWith('http://') ||
        rawUrl.startsWith('https://') ||
        rawUrl.startsWith('data:image')) {
      return rawUrl;
    }
    return 'https://mola.forloop.my.id/storage/$rawUrl';
  }

  factory User.fromJson(Map<String, dynamic> json) {
    final userMap = json['user'] is Map<String, dynamic>
        ? json['user'] as Map<String, dynamic>
        : json;
    final profileMap = json['profile'] is Map<String, dynamic>
        ? json['profile'] as Map<String, dynamic>
        : null;

    final email = (userMap['email'] ?? '').toString().trim();
    final rawFirst = (userMap['firstName'] ?? '').toString().trim();
    final rawLast = (userMap['lastName'] ?? '').toString().trim();
    final rawFullName =
        (profileMap?['full_name'] ?? userMap['name'] ?? '').toString().trim();

    final (splitFirst, splitLast) = _splitFullName(rawFullName);
    final firstName = rawFirst.isNotEmpty ? rawFirst : splitFirst;
    final lastName = rawFirst.isNotEmpty ? rawLast : splitLast;

    final rawUsername = (userMap['username'] ?? '').toString().trim();
    final username = rawUsername.isNotEmpty
        ? rawUsername
        : (email.contains('@') ? email.split('@').first : '');

    final city = (profileMap?['city'] ?? userMap['city'] ?? '').toString().trim();
    final province =
        (profileMap?['province'] ?? userMap['province'] ?? '').toString().trim();
    final postalCode =
        (profileMap?['postal_code'] ?? userMap['postal_code'] ?? '')
            .toString()
            .trim();

    final rawStreet = profileMap?['address'] ?? userMap['streetAddress'];
    final streetAddress = rawStreet is String && rawStreet.trim() != '-'
        ? rawStreet.trim()
        : (userMap['address'] is String && userMap['address'].toString().trim() != '-'
              ? userMap['address'].toString().trim()
              : '');

    final rawRole = (userMap['role'] ?? 'user').toString().trim();

    return User(
      id: (userMap['id'] as num? ?? 0).toInt(),
      username: username,
      email: email,
      firstName: firstName,
      lastName: lastName,
      image: _resolveAvatarUrl(userMap, profileMap),
      phone: _nonEmptyOrDash(userMap['phone']),
      gender: _nonEmptyOrDash(profileMap?['gender'] ?? userMap['gender']),
      birthDate: _nonEmptyOrDash(
        profileMap?['birth_date'] ??
            userMap['birth_date'] ??
            userMap['birthDate'],
      ),
      age: (userMap['age'] as num?)?.toInt(),
      role: rawRole.isEmpty ? 'user' : rawRole,
      address: _parseAddress(
        profileMap?['address'] ?? userMap['address'],
        city: city,
        province: province,
        postalCode: postalCode,
      ),
      streetAddress: streetAddress,
      city: city,
      province: province,
      postalCode: postalCode,
      isActive: userMap['is_active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'name': fullName,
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
      if (streetAddress.isNotEmpty) 'streetAddress': streetAddress,
      if (city.isNotEmpty) 'city': city,
      if (province.isNotEmpty) 'province': province,
      if (postalCode.isNotEmpty) 'postal_code': postalCode,
      'is_active': isActive,
    };
  }
}
