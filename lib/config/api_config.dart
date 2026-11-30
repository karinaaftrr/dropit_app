class ApiConfig {
  static const String baseUrl = 'https://dummyjson.com';
  static const String apiKey = 'moL@-2026';

  static Map<String, String> headers({String? bearerToken}) {
    final map = <String, String>{
      'Content-Type': 'application/json',
      'x-api-key': apiKey,
    };

    if (bearerToken != null && bearerToken.isNotEmpty) {
      map['Authorization'] = 'Bearer $bearerToken';
    }

    return map;
  }
}
