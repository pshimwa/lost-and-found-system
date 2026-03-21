String? validateSensitiveDocumentNumberForUi(
  String itemType,
  String? value,
) {
  final normalizedValue = (value ?? '').trim().toUpperCase();
  if (normalizedValue.isEmpty) {
    return 'Required';
  }

  if (itemType.toUpperCase() == 'NATIONAL_ID' &&
      !RegExp(r'^\d{16}$').hasMatch(normalizedValue)) {
    return 'National ID must be exactly 16 digits';
  }

  return null;
}
