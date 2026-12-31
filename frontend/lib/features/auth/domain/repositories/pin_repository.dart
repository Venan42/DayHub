enum PinVerificationResult { success, incorrect, lockedOut, notConfigured }

abstract final class PinCode {
  static const length = 6;

  static final _pattern = RegExp(r'^\d{6}$');

  static bool isValid(String pin) => _pattern.hasMatch(pin);
}

abstract interface class PinRepository {
  Future<bool> hasPin();

  Future<void> savePin(String pin);

  Future<PinVerificationResult> verifyPin(String pin);

  Future<void> clearPin();
}
