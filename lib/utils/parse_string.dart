@pragma('vm:prefer-inline')
String? nonNullOrEmptyString(String? value) {
  if (value == null || value.isEmpty) return null;
  return value;
}

@pragma('vm:prefer-inline')
int? parseIntOrNull(Object? value) {
  if (value == null) return null;
  if (value is int) return value;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}
