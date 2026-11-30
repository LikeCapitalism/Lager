import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/api_client.dart';
import '../theme/palette.dart';
import 'models.dart';

enum ThemeChoice { system, light, dark }

enum AuthMode { signUp, signIn }

const defaultServer = String.fromEnvironment(
  'LAGER_API',
  defaultValue: 'http://localhost:8080',
);

class AppState {
  const AppState({
    required this.onboarded,
    required this.accent,
    required this.theme,
    required this.serverUrl,
    required this.session,
    required this.draft,
    required this.authMode,
    required this.alertBadge,
  });

  final bool onboarded;
  final String accent;
  final ThemeChoice theme;
  final String serverUrl;
  final Session? session;
  final OnboardingDraft draft;
  final AuthMode authMode;
  final bool alertBadge;

  bool get signedIn => session != null;

  AppState copyWith({
    bool? onboarded,
    String? accent,
    ThemeChoice? theme,
    String? serverUrl,
    Session? Function()? session,
    OnboardingDraft? draft,
    AuthMode? authMode,
    bool? alertBadge,
  }) => AppState(
    onboarded: onboarded ?? this.onboarded,
    accent: accent ?? this.accent,
    theme: theme ?? this.theme,
    serverUrl: serverUrl ?? this.serverUrl,
    session: session == null ? this.session : session(),
    draft: draft ?? this.draft,
    authMode: authMode ?? this.authMode,
    alertBadge: alertBadge ?? this.alertBadge,
  );
}

final prefsProvider = Provider<SharedPreferences>(
  (ref) => throw StateError('prefsProvider must be overridden in main'),
);

final appStateProvider = NotifierProvider<AppController, AppState>(
  AppController.new,
);

class AppController extends Notifier<AppState> {
  static const _onboardedKey = 'onboarded';
  static const _accentKey = 'accent';
  static const _themeKey = 'theme';
  static const _serverKey = 'server';
  static const _sessionKey = 'session';
  static const _draftKey = 'draft';
  static const _authModeKey = 'auth_mode';
  static const _alertBadgeKey = 'alert_badge';

  SharedPreferences get _prefs => ref.read(prefsProvider);

  @override
  AppState build() {
    final prefs = ref.watch(prefsProvider);
    Map<String, dynamic>? decode(String key) {
      final raw = prefs.getString(key);
      return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
    }

    final session = decode(_sessionKey);
    final draft = decode(_draftKey);
    return AppState(
      onboarded: prefs.getBool(_onboardedKey) ?? false,
      accent: prefs.getString(_accentKey) ?? LagerAccent.fallback,
      theme: ThemeChoice.values.byName(
        prefs.getString(_themeKey) ?? ThemeChoice.system.name,
      ),
      serverUrl: prefs.getString(_serverKey) ?? defaultServer,
      session: session == null ? null : Session.fromJson(session),
      draft: draft == null
          ? const OnboardingDraft()
          : OnboardingDraft.fromJson(draft),
      authMode: AuthMode.values.byName(
        prefs.getString(_authModeKey) ?? AuthMode.signIn.name,
      ),
      alertBadge: prefs.getBool(_alertBadgeKey) ?? true,
    );
  }

  void _saveSession(Session? session) {
    if (session == null) {
      _prefs.remove(_sessionKey);
    } else {
      _prefs.setString(_sessionKey, jsonEncode(session.toJson()));
    }
    state = state.copyWith(session: () => session);
  }

  void setAccent(String name) {
    _prefs.setString(_accentKey, name);
    state = state.copyWith(accent: name);
  }

  void setTheme(ThemeChoice theme) {
    _prefs.setString(_themeKey, theme.name);
    state = state.copyWith(theme: theme);
  }

  void setServer(String url) {
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    _prefs.setString(_serverKey, cleaned);
    state = state.copyWith(serverUrl: cleaned);
  }

  void setAlertBadge(bool value) {
    _prefs.setBool(_alertBadgeKey, value);
    state = state.copyWith(alertBadge: value);
  }

  void updateDraft(OnboardingDraft draft) {
    _prefs.setString(_draftKey, jsonEncode(draft.toJson()));
    state = state.copyWith(draft: draft);
  }

  void finishOnboarding(AuthMode mode) {
    _prefs
      ..setBool(_onboardedKey, true)
      ..setString(_authModeKey, mode.name);
    state = state.copyWith(onboarded: true, authMode: mode);
  }

  void restartOnboarding() {
    _prefs.setBool(_onboardedKey, false);
    state = state.copyWith(onboarded: false);
  }

  void signedIn(Session session) {
    _prefs.remove(_draftKey);
    final accent = session.workspace?.accent;
    if (accent != null && LagerAccent.names.contains(accent)) {
      setAccent(accent);
    }
    state = state.copyWith(draft: const OnboardingDraft());
    _saveSession(session);
  }

  void updateTokens(TokenPair tokens) {
    final session = state.session;
    if (session == null) return;
    _saveSession(
      session.copyWith(
        accessToken: tokens.accessToken,
        refreshToken: tokens.refreshToken,
      ),
    );
  }

  void replaceProfile(User user, List<Workspace> workspaces) {
    final session = state.session;
    if (session == null) return;
    final active = workspaces.any((w) => w.id == session.activeWorkspaceId)
        ? session.activeWorkspaceId
        : (workspaces.isEmpty ? null : workspaces.first.id);
    _saveSession(
      Session(
        accessToken: session.accessToken,
        refreshToken: session.refreshToken,
        user: user,
        workspaces: workspaces,
        activeWorkspaceId: active,
      ),
    );
  }

  void replaceWorkspace(Workspace workspace) {
    final session = state.session;
    if (session == null) return;
    _saveSession(
      session.copyWith(
        workspaces: [
          for (final w in session.workspaces)
            w.id == workspace.id ? workspace : w,
        ],
      ),
    );
  }

  void switchWorkspace(String id) {
    final session = state.session;
    if (session == null) return;
    _saveSession(session.copyWith(activeWorkspaceId: id));
    final accent = session.workspaces.firstWhere((w) => w.id == id).accent;
    if (LagerAccent.names.contains(accent)) setAccent(accent);
  }

  void signOut() {
    _prefs.setString(_authModeKey, AuthMode.signIn.name);
    state = state.copyWith(authMode: AuthMode.signIn);
    _saveSession(null);
  }
}
