import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/providers/auth_providers.dart';
import '../../features/auth/presentation/providers/auth_state.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/pin_screen.dart';
import '../../features/auth/presentation/screens/profile_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/chat/presentation/screens/chat_screen.dart';
import '../../features/dashboard/presentation/screens/home_screen.dart';
import '../../features/finance/presentation/screens/credit_cards_screen.dart';
import '../../features/finance/presentation/screens/finance_screen.dart';
import '../../features/finance/presentation/screens/finance_transactions_screen.dart';
import '../../features/finance/presentation/screens/piggy_banks_screen.dart';
import '../../features/finance/presentation/screens/plans_screen.dart';
import '../../features/finance/presentation/screens/subscriptions_screen.dart';
import '../../features/finance/presentation/screens/wallets_screen.dart';
import '../../features/modules/presentation/screens/modules_screen.dart';
import '../navigation/app_shell.dart';

final routerProvider = Provider<GoRouter>((ref) {
  // O router é criado uma única vez; este notifier só reavalia o redirect.
  final authChanges = ValueNotifier(0);
  ref.listen(authProvider, (_, _) => authChanges.value++);

  final router = GoRouter(
    initialLocation: '/login',
    refreshListenable: authChanges,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final isLoggingIn =
          state.matchedLocation == '/login' ||
          state.matchedLocation == '/register';

      if (authState.status == AuthStatus.loading ||
          authState.status == AuthStatus.initial) {
        return null;
      }

      if (authState.status == AuthStatus.pinLocked) {
        return state.matchedLocation == '/pin/unlock' ? null : '/pin/unlock';
      }

      if (authState.status == AuthStatus.pinSetupRequired) {
        return state.matchedLocation == '/pin/setup' ? null : '/pin/setup';
      }

      if (authState.status != AuthStatus.authenticated && !isLoggingIn) {
        return '/login';
      }

      if (authState.status == AuthStatus.authenticated &&
          (isLoggingIn ||
              state.matchedLocation == '/pin/unlock' ||
              state.matchedLocation == '/pin/setup')) {
        return '/dashboard';
      }

      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (context, state) => const LoginScreen()),
      GoRoute(
        path: '/pin/unlock',
        builder: (context, state) => const PinScreen(isSetup: false),
      ),
      GoRoute(
        path: '/pin/setup',
        builder: (context, state) => const PinScreen(isSetup: true),
      ),
      GoRoute(
        path: '/pin/change',
        builder: (context, state) =>
            const PinScreen(isSetup: false, isChange: true),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) {
          return AppShell(currentPath: state.uri.toString(), child: child);
        },
        routes: [
          GoRoute(
            path: '/dashboard',
            builder: (context, state) => const HomeScreen(),
          ),
          GoRoute(
            path: '/chat',
            builder: (context, state) => const ChatScreen(),
          ),
          GoRoute(
            path: '/finance',
            builder: (context, state) => const FinanceScreen(),
          ),
          GoRoute(
            path: '/finance/transactions',
            builder: (context, state) => const FinanceTransactionsScreen(),
          ),
          GoRoute(
            path: '/finance/wallets',
            builder: (context, state) => const WalletsScreen(),
          ),
          GoRoute(
            path: '/finance/piggy-banks',
            builder: (context, state) => const PiggyBanksScreen(),
          ),
          GoRoute(
            path: '/finance/plans',
            builder: (context, state) => const PlansScreen(),
          ),
          GoRoute(
            path: '/finance/subscriptions',
            builder: (context, state) => const SubscriptionsScreen(),
          ),
          GoRoute(
            path: '/finance/credit-cards',
            builder: (context, state) => const CreditCardsScreen(),
          ),
          GoRoute(
            path: '/profile',
            builder: (context, state) => const ProfileScreen(),
          ),
          GoRoute(
            path: '/modules',
            builder: (context, state) => const ModulesScreen(),
          ),
        ],
      ),
    ],
  );

  ref.onDispose(() {
    router.dispose();
    authChanges.dispose();
  });

  return router;
});
