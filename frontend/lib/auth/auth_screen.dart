import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_client.dart';
import '../state/app_state.dart';
import '../state/providers.dart';
import '../theme/palette.dart';
import '../widgets/chunky_button.dart';
import '../widgets/common.dart';
import '../widgets/lager_mark.dart';
import '../widgets/option_card.dart';

class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late final _server = TextEditingController(
    text: ref.read(appStateProvider).serverUrl,
  );
  bool _busy = false;
  bool _editServer = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _server.dispose();
    super.dispose();
  }

  bool get _signUp {
    final state = ref.read(appStateProvider);
    return state.authMode == AuthMode.signUp && state.draft.complete;
  }

  bool get _valid {
    final emailOk = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
        .hasMatch(_email.text.trim());
    if (_signUp) {
      return emailOk &&
          _name.text.trim().isNotEmpty &&
          _password.text.length >= 8;
    }
    return emailOk && _password.text.isNotEmpty;
  }

  Future<void> _submit() async {
    if (!_valid || _busy) return;
    final app = ref.read(appStateProvider.notifier);
    if (_server.text.trim() != ref.read(appStateProvider).serverUrl) {
      app.setServer(_server.text);
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final auth = ref.read(authServiceProvider);
    try {
      final state = ref.read(appStateProvider);
      final session = _signUp
          ? await auth.signUp(
              name: _name.text.trim(),
              email: _email.text.trim(),
              password: _password.text,
              draft: state.draft,
              accent: state.accent,
            )
          : await auth.signIn(
              email: _email.text.trim(),
              password: _password.text,
            );
      HapticFeedback.mediumImpact();
      app.signedIn(session);
    } on ApiException catch (error) {
      HapticFeedback.heavyImpact();
      if (mounted) {
        setState(() {
          _busy = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = LagerTheme.accentOf(context);
    final state = ref.watch(appStateProvider);
    final signUp = _signUp;
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return CupertinoPageScaffold(
      backgroundColor: CupertinoColors.systemBackground,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
              children: [
                Center(
                  child: LagerMark(color: accent.color, size: 96, face: true),
                ),
                const SizedBox(height: 20),
                Text(
                  signUp ? 'Create your account' : 'Welcome back',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -1,
                    color: CupertinoColors.label.resolveFrom(context),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  signUp
                      ? 'You will own ${state.draft.workspaceName.trim()}.'
                      : 'Sign in to your Lager workspace.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17, color: secondary),
                ),
                const SizedBox(height: 28),
                AutofillGroup(
                  child: Column(
                    children: [
                      if (signUp) ...[
                        LagerField(
                          controller: _name,
                          placeholder: 'Your name',
                          autofillHints: const [AutofillHints.name],
                          textInputAction: TextInputAction.next,
                          onChanged: (_) => setState(() {}),
                        ),
                        const SizedBox(height: 12),
                      ],
                      LagerField(
                        controller: _email,
                        placeholder: 'Email',
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      LagerField(
                        controller: _password,
                        placeholder: signUp
                            ? 'Password (8+ characters)'
                            : 'Password',
                        obscure: true,
                        autofillHints: [
                          signUp
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        textInputAction: TextInputAction.done,
                        onChanged: (_) => setState(() {}),
                        onSubmitted: (_) => _submit(),
                      ),
                    ],
                  ),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: _error == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: 16),
                          child: ErrorBanner(message: _error!),
                        ),
                ),
                const SizedBox(height: 20),
                OptionCard(
                  title: 'Server',
                  subtitle: state.serverUrl,
                  leading: OptionGlyph(
                    icon: CupertinoIcons.cloud_fill,
                    color: accent.color,
                  ),
                  trailing: Icon(
                    _editServer
                        ? CupertinoIcons.chevron_up
                        : CupertinoIcons.chevron_down,
                    color: CupertinoColors.systemGrey.resolveFrom(context),
                    size: 18,
                  ),
                  onTap: () => setState(() => _editServer = !_editServer),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: _editServer
                      ? Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: LagerField(
                            controller: _server,
                            placeholder: defaultServer,
                            keyboardType: TextInputType.url,
                            mono: true,
                            onSubmitted: (value) {
                              ref
                                  .read(appStateProvider.notifier)
                                  .setServer(value);
                              setState(() => _editServer = false);
                            },
                          ),
                        )
                      : const SizedBox(width: double.infinity),
                ),
                const SizedBox(height: 28),
                ChunkyButton(
                  label: signUp ? 'Create account' : 'Sign in',
                  loading: _busy,
                  onPressed: _valid ? _submit : null,
                ),
                const SizedBox(height: 12),
                ChunkyButton(
                  label: signUp
                      ? 'I already have an account'
                      : 'New here? Set up Lager',
                  style: ChunkyStyle.plain,
                  onPressed: () {
                    final app = ref.read(appStateProvider.notifier);
                    if (signUp) {
                      app.finishOnboarding(AuthMode.signIn);
                    } else {
                      app.restartOnboarding();
                    }
                    setState(() => _error = null);
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
