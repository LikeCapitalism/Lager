import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'auth/auth_screen.dart';
import 'home/home_shell.dart';
import 'onboarding/onboarding_flow.dart';
import 'state/app_state.dart';
import 'theme/palette.dart';

class LagerApp extends ConsumerWidget {
  const LagerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(appStateProvider.select((s) => s.theme));
    final accentName = ref.watch(appStateProvider.select((s) => s.accent));
    return CupertinoApp(
      title: 'Lager',
      debugShowCheckedModeBanner: false,
      builder: (context, child) {
        final brightness = switch (theme) {
          ThemeChoice.system => MediaQuery.platformBrightnessOf(context),
          ThemeChoice.light => Brightness.light,
          ThemeChoice.dark => Brightness.dark,
        };
        final accent = LagerAccent.resolve(accentName, brightness);
        return LagerTheme(
          accent: accent,
          child: CupertinoTheme(
            data: CupertinoThemeData(
              brightness: brightness,
              primaryColor: accent.color,
              primaryContrastingColor: accent.on,
            ),
            child: child!,
          ),
        );
      },
      home: const _Root(),
    );
  }
}

class _Root extends ConsumerWidget {
  const _Root();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onboarded = ref.watch(appStateProvider.select((s) => s.onboarded));
    final session = ref.watch(
      appStateProvider.select(
        (s) => s.session == null
            ? null
            : '${s.session!.user.id}:${s.session!.workspace?.id}',
      ),
    );
    final (Widget page, String key) = !onboarded
        ? (const OnboardingFlow(), 'onboarding')
        : session == null
        ? (const AuthScreen(), 'auth')
        : (const HomeShell(), 'home:$session');
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 420),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: ScaleTransition(
          scale: Tween(begin: 0.98, end: 1.0).animate(animation),
          child: child,
        ),
      ),
      child: KeyedSubtree(key: ValueKey(key), child: page),
    );
  }
}
