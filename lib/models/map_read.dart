/// Safe readers for Firestore maps. Firestore gives numbers as `int` or
/// `double` and lists as `List<dynamic>`, and an old or hand-made
/// document can miss a field or hold the wrong type. These helpers never
/// throw: a missing or wrong value becomes the fallback.
library;

String readString(Object? value, [String fallback = '']) =>
    value is String ? value : fallback;

String? readOptionalString(Object? value) =>
    value is String && value.isNotEmpty ? value : null;

int readInt(Object? value, [int fallback = 0]) =>
    value is num ? value.toInt() : fallback;

double readDouble(Object? value, [double fallback = 0]) =>
    value is num ? value.toDouble() : fallback;

/// The strings in [value]; anything else in the list is skipped.
List<String> readStrings(Object? value) => [
  if (value is List)
    for (final item in value)
      if (item is String) item,
];

/// The maps in [value], each turned into a [T] by [convert]. Entries
/// that are not maps are skipped.
List<T> readMaps<T>(
  Object? value,
  T Function(Map<String, dynamic> map) convert,
) => [
  if (value is List)
    for (final item in value)
      if (item is Map) convert(Map<String, dynamic>.from(item)),
];
