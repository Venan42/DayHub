import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/core_providers.dart';

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';
  int _toggleCount = 0;

  @override
  ThemeMode build() {
    Future.microtask(_load);
    return ThemeMode.dark;
  }

  Future<void> _load() async {
    final toggleCount = _toggleCount;
    final saved = await ref.read(secureStorageProvider).read(key: _key);
    if (toggleCount != _toggleCount) return;

    if (saved == 'light') {
      state = ThemeMode.light;
    } else if (saved == 'dark') {
      state = ThemeMode.dark;
    }
  }

  Future<void> toggle() async {
    _toggleCount++;
    state = state == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    await ref
        .read(secureStorageProvider)
        .write(key: _key, value: state == ThemeMode.dark ? 'dark' : 'light');
  }
}

final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);
