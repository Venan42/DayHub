import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../domain/repositories/pin_repository.dart';

abstract interface class PinKeyValueStorage {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

class FlutterPinKeyValueStorage implements PinKeyValueStorage {
  final FlutterSecureStorage _storage;

  FlutterPinKeyValueStorage(this._storage);

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

class PinRepositoryImpl implements PinRepository {
  PinRepositoryImpl({
    required PinKeyValueStorage storage,
    DateTime Function()? clock,
  }) : _storage = storage,
       _clock = clock ?? DateTime.now;

  static const pinLength = 6;
  static const _pinKey = 'dayhub_app_pin';
  static const _failedAttemptsKey = 'dayhub_pin_failed_attempts';
  static const _lockoutUntilKey = 'dayhub_pin_lockout_until';
  static const _maxFailedAttempts = 5;
  static const _lockoutDuration = Duration(seconds: 30);

  static final _pinPattern = RegExp(r'^\d{6}$');

  final PinKeyValueStorage _storage;
  final DateTime Function() _clock;

  static bool isValidPin(String pin) => _pinPattern.hasMatch(pin);

  @override
  Future<bool> hasPin() async => await _storage.read(_pinKey) != null;

  @override
  Future<void> savePin(String pin) async {
    if (!isValidPin(pin)) {
      throw ArgumentError.value(pin, 'pin', 'PIN deve conter 6 dígitos');
    }

    await _storage.write(_pinKey, pin);
    await _clearAttemptState();
  }

  @override
  Future<PinVerificationResult> verifyPin(String pin) async {
    final savedPin = await _storage.read(_pinKey);
    if (savedPin == null) return PinVerificationResult.notConfigured;

    final lockoutUntil = int.tryParse(
      (await _storage.read(_lockoutUntilKey)) ?? '',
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
        int.tryParse((await _storage.read(_failedAttemptsKey)) ?? '') ?? 0;
    final nextFailedAttempts = failedAttempts + 1;
    if (nextFailedAttempts >= _maxFailedAttempts) {
      final until = _clock().add(_lockoutDuration).millisecondsSinceEpoch;
      await _storage.write(_lockoutUntilKey, until.toString());
      await _storage.delete(_failedAttemptsKey);
      return PinVerificationResult.lockedOut;
    }

    await _storage.write(_failedAttemptsKey, nextFailedAttempts.toString());
    return PinVerificationResult.incorrect;
  }

  @override
  Future<void> clearPin() async {
    await _storage.delete(_pinKey);
    await _clearAttemptState();
  }

  Future<void> _clearAttemptState() async {
    await _storage.delete(_failedAttemptsKey);
    await _storage.delete(_lockoutUntilKey);
  }
}
