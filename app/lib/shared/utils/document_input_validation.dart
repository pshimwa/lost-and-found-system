import 'package:flutter/services.dart';

/// Per-type document rules — single source of truth for validation, max length,
/// hint text, keyboard type, and input formatters.
class DocumentTypeRules {
  const DocumentTypeRules._({
    required this.maxLength,
    required this.hint,
    required this.keyboardType,
    this.formatters = const [],
    required this.validate,
  });

  final int maxLength;
  final String hint;
  final TextInputType keyboardType;
  final List<TextInputFormatter> formatters;
  final String? Function(String?) validate;

  static final _digitOnly = [FilteringTextInputFormatter.digitsOnly];
  static final _alphaNum = [FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]'))];

  static DocumentTypeRules forType(String itemType) {
    switch (itemType.toUpperCase()) {
      case 'NATIONAL_ID':
        return DocumentTypeRules._(
          maxLength: 16,
          hint: '16-digit Rwanda National ID number',
          keyboardType: TextInputType.number,
          formatters: _digitOnly,
          validate: (v) {
            final s = (v ?? '').trim();
            if (s.isEmpty) return 'Required';
            if (!RegExp(r'^\d{16}$').hasMatch(s)) return 'Must be exactly 16 digits';
            return null;
          },
        );
      case 'PASSPORT':
        return DocumentTypeRules._(
          maxLength: 9,
          hint: 'e.g. PC1234567 (letter + 2 letters + 6 digits)',
          keyboardType: TextInputType.text,
          formatters: _alphaNum,
          validate: (v) {
            final s = (v ?? '').trim().toUpperCase();
            if (s.isEmpty) return 'Required';
            // Rwanda passport: 2 letters + 7 digits OR 1 letter + 2 letters + 6 digits
            // Common format: 2 alpha chars + 7 digits = 9 chars total
            if (!RegExp(r'^[A-Z]{1,2}[0-9]{6,8}$').hasMatch(s)) {
              return 'Invalid passport number (e.g. PC1234567)';
            }
            return null;
          },
        );
      case 'DRIVING_LICENCE':
        return DocumentTypeRules._(
          maxLength: 16,
          hint: 'Rwanda driving licence number',
          keyboardType: TextInputType.text,
          formatters: _alphaNum,
          validate: (v) {
            final s = (v ?? '').trim();
            if (s.isEmpty) return 'Required';
            if (s.length < 4) return 'Enter a valid driving licence number';
            return null;
          },
        );
      case 'BANK_CARD':
        return DocumentTypeRules._(
          maxLength: 19,
          // bank card numbers are 13-19 digits, may include spaces
          hint: 'Card number on front (13–19 digits)',
          keyboardType: TextInputType.number,
          formatters: _digitOnly,
          validate: (v) {
            final s = (v ?? '').replaceAll(' ', '').trim();
            if (s.isEmpty) return 'Required';
            if (!RegExp(r'^\d{13,19}$').hasMatch(s)) return 'Card number must be 13–19 digits';
            return null;
          },
        );
      case 'STUDENT_CARD':
        return DocumentTypeRules._(
          maxLength: 20,
          hint: 'Student ID number on card',
          keyboardType: TextInputType.text,
          formatters: _alphaNum,
          validate: (v) {
            final s = (v ?? '').trim();
            if (s.isEmpty) return 'Required';
            if (s.length < 2) return 'Enter a valid student card number';
            return null;
          },
        );
      default:
        return DocumentTypeRules._(
          maxLength: 50,
          hint: 'Document number',
          keyboardType: TextInputType.text,
          formatters: const [],
          validate: (v) => (v == null || v.trim().isEmpty) ? 'Required' : null,
        );
    }
  }
}

/// Lightweight validator used in dialogs that don't use [DocumentTypeRules] directly.
String? validateSensitiveDocumentNumberForUi(String itemType, String? value) {
  return DocumentTypeRules.forType(itemType).validate(value);
}

class RegistryCollectionRules {
  const RegistryCollectionRules({
    required this.itemType,
    required this.documentNumberMaxLength,
    required this.documentNumberCharset,
    required this.requiresPassportExpiry,
    required this.requiresDrivingCategories,
    required this.requiresBankAccountNumber,
    required this.bankAccountNumberMaxLength,
  });

  final String itemType;
  final int documentNumberMaxLength;
  final String documentNumberCharset;
  final bool requiresPassportExpiry;
  final bool requiresDrivingCategories;
  final bool requiresBankAccountNumber;
  final int? bankAccountNumberMaxLength;

  static final _digitsOnly = [FilteringTextInputFormatter.digitsOnly];
  static final _alphaNumeric = [
    FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9]')),
  ];

  static int _readInt(dynamic value, int fallback) {
    if (value == null) return fallback;
    if (value is int) return value > 0 ? value : fallback;
    final parsed = int.tryParse('$value');
    if (parsed == null || parsed <= 0) return fallback;
    return parsed;
  }

  static bool _readBool(dynamic value, bool fallback) {
    if (value == null) return fallback;
    if (value is bool) return value;
    if (value is num) return value != 0;
    final normalized = '$value'.trim().toLowerCase();
    if (['true', '1', 'yes', 'on'].contains(normalized)) return true;
    if (['false', '0', 'no', 'off'].contains(normalized)) return false;
    return fallback;
  }

  static RegistryCollectionRules defaultsForType(String itemType) {
    final normalized = itemType.toUpperCase();
    switch (normalized) {
      case 'NATIONAL_ID':
        return const RegistryCollectionRules(
          itemType: 'NATIONAL_ID',
          documentNumberMaxLength: 16,
          documentNumberCharset: 'NUMERIC_ONLY',
          requiresPassportExpiry: false,
          requiresDrivingCategories: false,
          requiresBankAccountNumber: false,
          bankAccountNumberMaxLength: null,
        );
      case 'PASSPORT':
        return const RegistryCollectionRules(
          itemType: 'PASSPORT',
          documentNumberMaxLength: 9,
          documentNumberCharset: 'ALPHANUMERIC',
          requiresPassportExpiry: true,
          requiresDrivingCategories: false,
          requiresBankAccountNumber: false,
          bankAccountNumberMaxLength: null,
        );
      case 'DRIVING_LICENCE':
        return const RegistryCollectionRules(
          itemType: 'DRIVING_LICENCE',
          documentNumberMaxLength: 16,
          documentNumberCharset: 'ALPHANUMERIC',
          requiresPassportExpiry: false,
          requiresDrivingCategories: true,
          requiresBankAccountNumber: false,
          bankAccountNumberMaxLength: null,
        );
      case 'BANK_CARD':
        return const RegistryCollectionRules(
          itemType: 'BANK_CARD',
          documentNumberMaxLength: 19,
          documentNumberCharset: 'NUMERIC_ONLY',
          requiresPassportExpiry: false,
          requiresDrivingCategories: false,
          requiresBankAccountNumber: true,
          bankAccountNumberMaxLength: 16,
        );
      case 'STUDENT_CARD':
        return const RegistryCollectionRules(
          itemType: 'STUDENT_CARD',
          documentNumberMaxLength: 20,
          documentNumberCharset: 'ALPHANUMERIC',
          requiresPassportExpiry: false,
          requiresDrivingCategories: false,
          requiresBankAccountNumber: false,
          bankAccountNumberMaxLength: null,
        );
      default:
        return const RegistryCollectionRules(
          itemType: '',
          documentNumberMaxLength: 50,
          documentNumberCharset: 'ALPHANUMERIC',
          requiresPassportExpiry: false,
          requiresDrivingCategories: false,
          requiresBankAccountNumber: false,
          bankAccountNumberMaxLength: null,
        );
    }
  }

  factory RegistryCollectionRules.fromCollection(
    Map<String, dynamic>? collection, {
    String? itemTypeFallback,
  }) {
    final itemType =
        (collection?['item_type'] as String? ?? itemTypeFallback ?? '').toUpperCase();
    final defaults = defaultsForType(itemType);
    return RegistryCollectionRules(
      itemType: itemType,
      documentNumberMaxLength: _readInt(
        collection?['document_number_max_length'],
        defaults.documentNumberMaxLength,
      ),
      documentNumberCharset:
          '${collection?['document_number_charset'] ?? defaults.documentNumberCharset}'
              .toUpperCase(),
      requiresPassportExpiry: itemType == 'PASSPORT'
          ? _readBool(
              collection?['requires_passport_expiry'],
              defaults.requiresPassportExpiry,
            )
          : false,
      requiresDrivingCategories: itemType == 'DRIVING_LICENCE'
          ? _readBool(
              collection?['requires_driving_categories'],
              defaults.requiresDrivingCategories,
            )
          : false,
      requiresBankAccountNumber: itemType == 'BANK_CARD'
          ? _readBool(
              collection?['requires_bank_account_number'],
              defaults.requiresBankAccountNumber,
            )
          : false,
      bankAccountNumberMaxLength: itemType == 'BANK_CARD'
          ? _readInt(
              collection?['bank_account_number_max_length'],
              defaults.bankAccountNumberMaxLength ?? 16,
            )
          : null,
    );
  }

  List<TextInputFormatter> get documentInputFormatters {
    return documentNumberCharset == 'NUMERIC_ONLY'
        ? _digitsOnly
        : _alphaNumeric;
  }

  TextInputType get documentKeyboardType {
    return documentNumberCharset == 'NUMERIC_ONLY'
        ? TextInputType.number
        : TextInputType.text;
  }

  String get documentHint {
    final typeLabel = itemType.replaceAll('_', ' ').toLowerCase();
    final charsetLabel = documentNumberCharset == 'NUMERIC_ONLY'
        ? 'digits only'
        : 'letters and numbers only';
    return '$typeLabel number, max $documentNumberMaxLength chars, $charsetLabel';
  }

  String? validateDocumentNumber(String? value) {
    final raw = (value ?? '').trim().toUpperCase();
    if (raw.isEmpty) {
      return 'Required';
    }
    if (documentNumberCharset == 'NUMERIC_ONLY' &&
        !RegExp(r'^\d+$').hasMatch(raw)) {
      return 'Use digits only';
    }
    if (documentNumberCharset == 'ALPHANUMERIC' &&
        !RegExp(r'^[A-Z0-9]+$').hasMatch(raw)) {
      return 'Use letters and numbers only';
    }
    if (raw.length > documentNumberMaxLength) {
      return 'Max $documentNumberMaxLength characters';
    }
    return null;
  }

  Map<String, dynamic> toPayload() {
    return {
      'document_number_max_length': documentNumberMaxLength,
      'document_number_charset': documentNumberCharset,
      'requires_passport_expiry': requiresPassportExpiry,
      'requires_driving_categories': requiresDrivingCategories,
      'requires_bank_account_number': requiresBankAccountNumber,
      'bank_account_number_max_length':
          requiresBankAccountNumber ? bankAccountNumberMaxLength : null,
    };
  }
}
