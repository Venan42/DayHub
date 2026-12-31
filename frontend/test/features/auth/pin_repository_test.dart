import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/auth/data/repositories/pin_repository_impl.dart';
import 'package:frontend/features/auth/domain/repositories/pin_repository.dart';

class _MemoryPinStorage implements PinKeyValueStorage {
  final values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

void main() {
  late _MemoryPinStorage storage;
  late DateTime now;
  late PinRepositoryImpl repository;

  setUp(() {
    storage = _MemoryPinStorage();
    now = DateTime.utc(2026, 12, 30);
    repository = PinRepositoryImpl(storage: storage, clock: () => now);
  });

  test('saves and verifies a six-digit PIN', () async {
    await repository.savePin('482916');

    expect(await repository.hasPin(), isTrue);
    expect(await repository.verifyPin('482916'), PinVerificationResult.success);
  });

  test('rejects invalid PINs', () async {
    await expectLater(repository.savePin('123'), throwsArgumentError);
    await expectLater(repository.savePin('12a456'), throwsArgumentError);
  });

  test(
    'locks verification after five failures and unlocks after cooldown',
    () async {
      await repository.savePin('482916');

      for (var attempt = 0; attempt < 4; attempt++) {
        expect(
          await repository.verifyPin('000000'),
          PinVerificationResult.incorrect,
        );
      }
      expect(
        await repository.verifyPin('000000'),
        PinVerificationResult.lockedOut,
      );
      expect(
        await repository.verifyPin('482916'),
        PinVerificationResult.lockedOut,
      );

      now = now.add(const Duration(seconds: 31));
      expect(
        await repository.verifyPin('482916'),
        PinVerificationResult.success,
      );
    },
  );

  test('clears PIN and failed-attempt state', () async {
    await repository.savePin('482916');
    await repository.verifyPin('000000');
    await repository.clearPin();

    expect(await repository.hasPin(), isFalse);
    expect(
      await repository.verifyPin('482916'),
      PinVerificationResult.notConfigured,
    );
  });
}
