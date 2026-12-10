class ActivityHistory {
  final int id;
  final String activity;
  final String description;
  final String createdAt;

  ActivityHistory({
    required this.id,
    required this.activity,
    required this.description,
    this.createdAt = '',
  });

  factory ActivityHistory.fromJson(Map<String, dynamic> json) {
    return ActivityHistory(
      id: (json['id'] as num? ?? 0).toInt(),
      activity: (json['activity'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      createdAt: (json['created_at'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'activity': activity,
      'description': description,
      'created_at': createdAt,
    };
  }
}
