/// Phone number normalization, validation, and masking utilities for
/// Indian mobile numbers (+91) and international E.164 inputs.
class PhoneUtils {
  const PhoneUtils._();

  static final RegExp _indianMobileRegex = RegExp(r'^[6-9]\d{9}$');

  /// Extracts digits and validates a 10-digit Indian mobile number starting with 6-9.
  static bool isValidIndianMobile(String raw) {
    final digits = raw.replaceAll(RegExp(r'\D'), '');
    return _indianMobileRegex.hasMatch(digits);
  }

  /// Normalizes a country code + national number into E.164 format (e.g. `+919822012345`).
  static String normalizeToE164({
    String countryCode = '+91',
    required String nationalNumber,
  }) {
    final cleanCode = countryCode.startsWith('+')
        ? '+${countryCode.replaceAll(RegExp(r'\D'), '')}'
        : '+${countryCode.replaceAll(RegExp(r'\D'), '')}';
    var digits = nationalNumber.replaceAll(RegExp(r'\D'), '');
    if (cleanCode == '+91' && digits.length == 12 && digits.startsWith('91')) {
      digits = digits.substring(2);
    } else if (digits.length == 11 && digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    return '$cleanCode$digits';
  }

  /// Masks an E.164 phone number for OTP confirmation UI, e.g. `+91 XXXXXXX321`.
  static String maskPhone(String phoneE164) {
    if (phoneE164.length < 6) return phoneE164;
    final last3 = phoneE164.substring(phoneE164.length - 3);
    final prefix = phoneE164.startsWith('+91') ? '+91 ' : '';
    final maskedLen = (phoneE164.length - prefix.trim().length - 3).clamp(4, 10);
    return '$prefix${'X' * maskedLen}$last3';
  }
}
