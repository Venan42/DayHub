enum PinVerificationResult { success, incorrect, lockedOut, notConfigured }

abstract interface class PinRepository {
  Future<bool> hasPin();

  Future<void> savePin(String pin);

  Future<PinVerificationResult> verifyPin(String pin);

  Future<void> clearPin();
}
