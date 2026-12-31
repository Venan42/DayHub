import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/app.dart';
import 'package:frontend/core/theme/app_colors.dart';
import 'package:frontend/core/theme/app_theme.dart';
import 'package:frontend/core/theme/theme_provider.dart';
import 'package:frontend/features/auth/presentation/providers/auth_notifier.dart';
import 'package:frontend/features/auth/presentation/providers/auth_providers.dart';
import 'package:frontend/features/auth/presentation/providers/auth_state.dart';

void main() {
  test('dark card text styles use readable foreground colors', () {
    final theme = AppTheme.dark;

    expect(theme.colorScheme.onSurface, AppColors.lightText);
    expect(theme.textTheme.titleMedium?.color, AppColors.lightText);
    expect(theme.textTheme.bodySmall?.color, AppColors.lightText);
  });

  test('light card text styles use readable foreground colors', () {
    final theme = AppTheme.light;

    expect(theme.colorScheme.onSurface, AppColors.darkText);
    expect(theme.textTheme.titleMedium?.color, AppColors.darkText);
    expect(theme.textTheme.bodySmall?.color, AppColors.darkText);
  });

  test('light and dark themes expose red primary colors', () {
    expect(AppTheme.dark.colorScheme.primary, AppColors.accentRed);
    expect(AppTheme.light.colorScheme.primary, AppColors.accentRedLight);
  });

  testWidgets('theme toggle does not produce text-style interpolation errors', (
    tester,
  ) async {
    var themeMode = ThemeMode.dark;
    late StateSetter updateTheme;

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (context, setState) {
          updateTheme = setState;
          return MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: themeMode,
            home: const Scaffold(
              body: Card(
                child: ListTile(
                  title: Text('Card title'),
                  subtitle: Text('Card body'),
                ),
              ),
            ),
          );
        },
      ),
    );
    await tester.pumpAndSettle();

    updateTheme(() => themeMode = ThemeMode.light);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('app theme button can be toggled repeatedly', (tester) async {
    final previousPlatform = debugDefaultTargetPlatformOverride;
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    addTearDown(() => debugDefaultTargetPlatformOverride = previousPlatform);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          themeModeProvider.overrideWith(_TestThemeModeNotifier.new),
          authProvider.overrideWith(_TestAuthNotifier.new),
        ],
        child: const DayHubApp(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);

    await tester.tap(find.byType(TextFormField).first);
    await tester.pump();
    final themeButton = find.byType(IconButton);
    for (var toggle = 0; toggle < 2; toggle++) {
      await tester.tap(themeButton);
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);
    }
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
  });
}

class _TestThemeModeNotifier extends ThemeModeNotifier {
  @override
  ThemeMode build() => ThemeMode.dark;

  @override
  Future<void> toggle() async {
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
  }
}

class _TestAuthNotifier extends AuthNotifier {
  @override
  AuthState build() => const AuthState(status: AuthStatus.unauthenticated);
}
