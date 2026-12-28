import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>(
  (ref) => ThemeModeNotifier(),
);

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  static const _key = 'stepsy_theme_mode';
  bool _changed = false;
  // ignore: use_super_parameters
  ThemeModeNotifier([ThemeMode initial = ThemeMode.system]) : super(initial) {
    _restore();
  }

  static Future<ThemeMode> savedMode() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      return ThemeMode.values.firstWhere(
        (mode) => mode.name == saved,
        orElse: () => ThemeMode.system,
      );
    } catch (_) {
      return ThemeMode.system;
    }
  }

  Future<void> _restore() async {
    final saved = await savedMode();
    if (!mounted || _changed) return;
    state = saved;
  }

  Future<void> select(ThemeMode mode) async {
    _changed = true;
    state = mode;
    await (await SharedPreferences.getInstance()).setString(_key, mode.name);
  }
}

Future<void> showAppearanceSettings(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final selected = ref.watch(themeModeProvider);
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Appearance',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                for (final mode in ThemeMode.values)
                  ListTile(
                    leading: Icon(switch (mode) {
                      ThemeMode.system => Icons.brightness_auto_outlined,
                      ThemeMode.light => Icons.light_mode_outlined,
                      ThemeMode.dark => Icons.dark_mode_outlined,
                    }),
                    title: Text(switch (mode) {
                      ThemeMode.system => 'Use device setting',
                      ThemeMode.light => 'Light',
                      ThemeMode.dark => 'Dark',
                    }),
                    subtitle: mode == ThemeMode.system
                        ? const Text('Match your phone automatically')
                        : null,
                    trailing: selected == mode
                        ? const Icon(Icons.check_rounded)
                        : null,
                    selected: selected == mode,
                    onTap: () =>
                        ref.read(themeModeProvider.notifier).select(mode),
                  ),
              ],
            ),
          );
        },
      ),
    );
