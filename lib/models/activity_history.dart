class ActivityHistory {
  final int id;
  final String activity;
  final String description;
  final String createdAt;
  final int? userId;
  final String username;
  final String userFullName;
  final String userRole;
  final String? transactionId;
  final Map<String, dynamic>? metadata;
  final Map<String, dynamic>? receipt;

  ActivityHistory({
    required this.id,
    required this.activity,
    required this.description,
    this.createdAt = '',
    this.userId,
    this.username = '',
    this.userFullName = '',
    this.userRole = '',
    this.transactionId,
    this.metadata,
    this.receipt,
  });

  bool get isPurchase =>
      activity.trim().toLowerCase() == 'purchase' ||
      (transactionId != null && transactionId!.trim().isNotEmpty);

  bool get isLogin => activity.trim().toLowerCase() == 'login';

  static Map<String, dynamic>? _asMap(dynamic value) {
    if (value is Map) {
      return Map<String, dynamic>.from(value);
    }
    return null;
  }

  static int? _parseNullableInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  factory ActivityHistory.fromJson(Map<String, dynamic> json) {
    final userMap = _asMap(json['user']);
    final metadataMap = _asMap(json['metadata']);
    final receiptMap = _asMap(json['receipt']);

    final rawEmail = (userMap?['email'] ?? '').toString().trim();
    final rawUsername =
        (json['username'] ??
                userMap?['username'] ??
                metadataMap?['username'] ??
                '')
            .toString()
            .trim();
    final resolvedUsername = rawUsername.isNotEmpty
        ? rawUsername
        : (rawEmail.contains('@') ? rawEmail.split('@').first : '');

    final rawTxId =
        (json['transaction_id'] ??
                metadataMap?['transaction_id'] ??
                receiptMap?['transaction_id'] ??
                '')
            .toString()
            .trim();

    return ActivityHistory(
      id: (json['id'] as num? ?? 0).toInt(),
      activity: (json['activity'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
      userId:
          _parseNullableInt(json['user_id']) ??
          _parseNullableInt(userMap?['id']) ??
          _parseNullableInt(metadataMap?['user_id']),
      username: resolvedUsername,
      userFullName:
          (json['user_full_name'] ??
                  userMap?['name'] ??
                  metadataMap?['user_full_name'] ??
                  '')
              .toString()
              .trim(),
      userRole:
          (json['user_role'] ??
                  userMap?['role'] ??
                  metadataMap?['user_role'] ??
                  '')
              .toString()
              .trim(),
      transactionId: rawTxId.isEmpty ? null : rawTxId,
      metadata: metadataMap,
      receipt: receiptMap,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'activity': activity,
      'description': description,
      'created_at': createdAt,
      if (userId != null) 'user_id': userId,
      if (username.isNotEmpty) 'username': username,
      if (userFullName.isNotEmpty) 'user_full_name': userFullName,
      if (userRole.isNotEmpty) 'user_role': userRole,
      if (transactionId != null && transactionId!.isNotEmpty)
        'transaction_id': transactionId,
      if (metadata != null) 'metadata': metadata,
      if (receipt != null) 'receipt': receipt,
    };
  }
}
