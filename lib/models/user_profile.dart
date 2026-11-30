class UserProfile {
  final int id;
  final String username;
  final String email;
  final String firstName;
  final String lastName;
  final String gender;
  final String image;
  final String phone;
  final String role;
  final String university;
  final String companyName;
  final String companyTitle;

  const UserProfile({
    required this.id,
    required this.username,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.gender,
    required this.image,
    this.phone = '-',
    this.role = 'user',
    this.university = '-',
    this.companyName = '-',
    this.companyTitle = '-',
  });

  String get fullName {
    final combined = '$firstName $lastName'.trim();
    return combined.isEmpty ? username : combined;
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final company = json['company'] is Map<String, dynamic>
        ? json['company'] as Map<String, dynamic>
        : null;

    return UserProfile(
      id: (json['id'] as num?)?.toInt() ?? 0,
      username: (json['username'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      firstName: (json['firstName'] ?? '').toString(),
      lastName: (json['lastName'] ?? '').toString(),
      gender: (json['gender'] ?? '-').toString(),
      image: (json['image'] ?? '').toString(),
      phone: (json['phone'] ?? '-').toString(),
      role: (json['role'] ?? 'user').toString(),
      university: (json['university'] ?? '-').toString(),
      companyName: (company?['name'] ?? '-').toString(),
      companyTitle: (company?['title'] ?? '-').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'username': username,
      'email': email,
      'firstName': firstName,
      'lastName': lastName,
      'gender': gender,
      'image': image,
      'phone': phone,
      'role': role,
      'university': university,
    };
  }
}
