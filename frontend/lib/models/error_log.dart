class ErrorLogEntry {
  const ErrorLogEntry({
    required this.id,
    required this.source,
    required this.level,
    required this.message,
    this.stack,
    required this.createdAt,
  });

  final String id;
  final String source;
  final String level;
  final String message;
  final String? stack;
  final DateTime createdAt;

  factory ErrorLogEntry.fromJson(Map<String, dynamic> json) {
    return ErrorLogEntry(
      id: json['id'] as String,
      source: json['source'] as String,
      level: json['level'] as String,
      message: json['message'] as String,
      stack: json['stack'] as String?,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
