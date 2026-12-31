import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:frontend/core/errors/error_mapper.dart';
import 'package:frontend/core/errors/failure.dart';

import '../../domain/repositories/pin_repository.dart';
import 'auth_providers.dart';
import 'auth_state.dart';

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    Future.microtask(() => checkAuthStatus());
    return const AuthState();
  }

  Future<void> checkAuthStatus() async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      final repository = ref.read(authRepositoryProvider);
      final token = await repository.getSavedToken();
      if (token == null) {
        state = state.copyWith(status: AuthStatus.unauthenticated);
        return;
      }
      final user = await repository.getMe();
      final pinRepository = ref.read(pinRepositoryProvider);
      final hasPin = await pinRepository.hasPin();
      state = AuthState(
        status: hasPin ? AuthStatus.pinLocked : AuthStatus.pinSetupRequired,
        user: user,
      );
    } on DioException catch (e) {
      // Só apaga o token se o servidor o recusou.
      if (e.response?.statusCode == 401) {
        await ref.read(authRepositoryProvider).logout();
        state = state.copyWith(status: AuthStatus.unauthenticated);
        return;
      }
      state = state.copyWith(
        status: AuthStatus.error,
        failure: ErrorMapper.fromDioException(e),
      );
    } catch (_) {
      state = state.copyWith(
        status: AuthStatus.error,
        failure: const UnknownFailure('Não foi possível verificar sua sessão.'),
      );
    }
  }

  Future<void> login(String email, String password) async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      final repository = ref.read(authRepositoryProvider);
      final user = await repository.login(email: email, password: password);
      final hasPin = await ref.read(pinRepositoryProvider).hasPin();
      state = AuthState(
        status: hasPin ? AuthStatus.authenticated : AuthStatus.pinSetupRequired,
        user: user,
      );
    } on DioException catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        failure: ErrorMapper.fromDioException(e),
      );
    } catch (_) {
      state = state.copyWith(
        status: AuthStatus.error,
        failure: const UnknownFailure('Erro inesperado na autenticação'),
      );
    }
  }

  Future<void> register(String name, String email, String password) async {
    state = state.copyWith(status: AuthStatus.loading);
    try {
      final repository = ref.read(authRepositoryProvider);
      final user = await repository.register(
        name: name,
        email: email,
        password: password,
      );
      final hasPin = await ref.read(pinRepositoryProvider).hasPin();
      state = AuthState(
        status: hasPin ? AuthStatus.authenticated : AuthStatus.pinSetupRequired,
        user: user,
      );
    } on DioException catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        failure: ErrorMapper.fromDioException(e),
      );
    } catch (_) {
      state = state.copyWith(
        status: AuthStatus.error,
        failure: const UnknownFailure('Erro inesperado na autenticação'),
      );
    }
  }

  Future<void> setupPin(String pin) async {
    await ref.read(pinRepositoryProvider).savePin(pin);
    final user = state.user;
    state = AuthState(
      status: user == null
          ? AuthStatus.unauthenticated
          : AuthStatus.authenticated,
      user: user,
    );
  }

  Future<PinVerificationResult> unlockWithPin(String pin) async {
    final result = await ref.read(pinRepositoryProvider).verifyPin(pin);
    if (result == PinVerificationResult.success) {
      final user = state.user;
      state = AuthState(
        status: user == null
            ? AuthStatus.unauthenticated
            : AuthStatus.authenticated,
        user: user,
      );
    }
    return result;
  }

  Future<void> changePin(String pin) async {
    await ref.read(pinRepositoryProvider).savePin(pin);
  }

  Future<void> resetPinWithPassword() async {
    await ref.read(pinRepositoryProvider).clearPin();
    await ref.read(authRepositoryProvider).logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  Future<void> logout() async {
    await ref.read(pinRepositoryProvider).clearPin();
    await ref.read(authRepositoryProvider).logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}
