import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/auth/domain/entities/user_entity.dart';
import 'package:frontend/features/auth/domain/repositories/auth_repository.dart';
import 'package:frontend/features/auth/domain/repositories/pin_repository.dart';
import 'package:frontend/features/auth/presentation/providers/auth_providers.dart';
import 'package:frontend/features/auth/presentation/providers/auth_state.dart';

class _FakeAuthRepository implements AuthRepository {
  String? token = 'saved-token';
  final user = UserEntity(
    id: 'user-id',
    name: 'DayHub User',
    email: 'user@example.com',
    createdAt: DateTime.utc(2026),
  );

  @override
  Future<String?> getSavedToken() async => token;

  @override
  Future<UserEntity> getMe() async => user;

  @override
  Future<UserEntity> login({
    required String email,
    required String password,
  }) async {
    token = 'saved-token';
    return user;
  }

  @override
  Future<UserEntity> register({
    required String name,
    required String email,
    required String password,
  }) async {
    token = 'saved-token';
    return user;
  }

  @override
  Future<void> logout() async {
    token = null;
  }
}

class _FakePinRepository implements PinRepository {
  String? pin;

  @override
  Future<void> clearPin() async {
    pin = null;
  }

  @override
  Future<bool> hasPin() async => pin != null;

  @override
  Future<void> savePin(String pin) async {
    this.pin = pin;
  }

  @override
  Future<PinVerificationResult> verifyPin(String pin) async => this.pin == pin
      ? PinVerificationResult.success
      : PinVerificationResult.incorrect;
}

void main() {
  test('valid saved session requires PIN setup or PIN unlock', () async {
    final authRepository = _FakeAuthRepository();
    final pinRepository = _FakePinRepository();
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepository),
        pinRepositoryProvider.overrideWithValue(pinRepository),
      ],
    );
    addTearDown(container.dispose);

    container.read(authProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(authProvider).status, AuthStatus.pinSetupRequired);

    await container.read(authProvider.notifier).setupPin('482916');
    expect(container.read(authProvider).status, AuthStatus.authenticated);

    await container.read(authProvider.notifier).checkAuthStatus();
    expect(container.read(authProvider).status, AuthStatus.pinLocked);
    expect(
      await container.read(authProvider.notifier).unlockWithPin('482916'),
      PinVerificationResult.success,
    );
    expect(container.read(authProvider).status, AuthStatus.authenticated);

    await container.read(authProvider.notifier).logout();
    expect(container.read(authProvider).status, AuthStatus.unauthenticated);
    expect(authRepository.token, isNull);
    expect(pinRepository.pin, isNull);
  });

  test('forgotten PIN requires a fresh password login and new PIN', () async {
    final authRepository = _FakeAuthRepository();
    final pinRepository = _FakePinRepository()..pin = '482916';
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(authRepository),
        pinRepositoryProvider.overrideWithValue(pinRepository),
      ],
    );
    addTearDown(container.dispose);

    container.read(authProvider);
    await Future<void>.delayed(Duration.zero);
    await container.read(authProvider.notifier).resetPinWithPassword();

    expect(authRepository.token, isNull);
    expect(pinRepository.pin, isNull);
    expect(container.read(authProvider).status, AuthStatus.unauthenticated);

    await container.read(authProvider.notifier).login('user@example.com', 'pw');
    expect(container.read(authProvider).status, AuthStatus.pinSetupRequired);
  });
}
