import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/repositories/pin_repository.dart';

abstract interface class PinKeyValueStorage {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

class FlutterPinKeyValueStorage implements PinKeyValueStorage {
  FlutterPinKeyValueStorage(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class PinRepositoryImpl implements PinRepository {
  PinRepositoryImpl({required this.storage, DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  static const _pinKey = 'dayhub_app_pin';
  static const _failedAttemptsKey = 'dayhub_pin_failed_attempts';
  static const _lockoutUntilKey = 'dayhub_pin_lockout_until';
  static const _maxFailedAttempts = 5;
  static const _lockoutDuration = Duration(seconds: 30);

  final PinKeyValueStorage storage;
  final DateTime Function() _clock;

  @override
  Future<bool> hasPin() async => await storage.read(_pinKey) != null;

  @override
  Future<void> savePin(String pin) async {
    if (!PinCode.isValid(pin)) {
      throw ArgumentError.value(pin, 'pin', 'PIN deve conter 6 dígitos');
    }

    await storage.write(_pinKey, pin);
    await _clearAttemptState();
  }

  @override
  Future<PinVerificationResult> verifyPin(String pin) async {
    final savedPin = await storage.read(_pinKey);
    if (savedPin == null) return PinVerificationResult.notConfigured;

    final lockoutUntil = int.tryParse(
      (await storage.read(_lockoutUntilKey)) ?? '',
    );
    if (lockoutUntil != null &&
        _clock().millisecondsSinceEpoch < lockoutUntil) {
      return PinVerificationResult.lockedOut;
    }

    if (pin == savedPin) {
      await _clearAttemptState();
      return PinVerificationResult.success;
    }

    final failedAttempts =
        int.tryParse((await storage.read(_failedAttemptsKey)) ?? '') ?? 0;
    final nextFailedAttempts = failedAttempts + 1;
    if (nextFailedAttempts >= _maxFailedAttempts) {
      final until = _clock().add(_lockoutDuration).millisecondsSinceEpoch;
      await storage.write(_lockoutUntilKey, until.toString());
      await storage.delete(_failedAttemptsKey);
      return PinVerificationResult.lockedOut;
    }

    await storage.write(_failedAttemptsKey, nextFailedAttempts.toString());
    return PinVerificationResult.incorrect;
  }

  @override
  Future<void> clearPin() async {
    await storage.delete(_pinKey);
    await _clearAttemptState();
  }

  Future<void> _clearAttemptState() async {
    await storage.delete(_failedAttemptsKey);
    await storage.delete(_lockoutUntilKey);
  }
}
