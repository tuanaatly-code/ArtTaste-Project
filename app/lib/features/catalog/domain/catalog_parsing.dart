import 'package:cloud_firestore/cloud_firestore.dart';

String readRequiredString(Map<String, Object?> data, String key) {
  final value = data[key];
  if (value is String && value.trim().isNotEmpty) {
    return value;
  }
  throw FormatException('$key must be a non-empty string');
}

String? readOptionalString(Map<String, Object?> data, String key) {
  final value = data[key];
  if (value is String && value.trim().isNotEmpty) {
    return value;
  }
  return null;
}

List<String> readStringList(Map<String, Object?> data, String key) {
  final value = data[key];
  if (value == null) {
    return const [];
  }
  if (value is List) {
    return value.whereType<String>().toList(growable: false);
  }
  throw FormatException('$key must be a list');
}

bool readRequiredBool(Map<String, Object?> data, String key) {
  final value = data[key];
  if (value is bool) {
    return value;
  }
  throw FormatException('$key must be a boolean');
}

bool? readOptionalBool(Map<String, Object?> data, String key) {
  final value = data[key];
  if (value == null) {
    return null;
  }
  if (value is bool) {
    return value;
  }
  throw FormatException('$key must be a boolean');
}

int readRequiredInt(Map<String, Object?> data, String key) {
  final value = data[key];
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  throw FormatException('$key must be an integer');
}

DateTime? readTimestamp(Object? value) {
  if (value is Timestamp) {
    return value.toDate().toUtc();
  }
  if (value is DateTime) {
    return value.toUtc();
  }
  return null;
}
