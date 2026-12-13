import 'package:flutter/services.dart';

/// Turns letters into lower case while the user types, so a handle field
/// shows exactly what is saved: "BEREN" appears as "beren" at once.
class LowercaseInputFormatter extends TextInputFormatter {
  const LowercaseInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final lower = newValue.text.toLowerCase();
    if (lower == newValue.text) return newValue;
    // Only works when lower-casing keeps the length (plain ASCII); other
    // letters are left for the handle check to reject.
    if (lower.length != newValue.text.length) return newValue;
    return newValue.copyWith(text: lower);
  }
}
