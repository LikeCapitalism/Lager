import '../state/models.dart';
import 'api_client.dart';

class AuthService {
  const AuthService(this.api);

  final ApiClient api;

  Future<Session> signUp({
    required String name,
    required String email,
    required String password,
    required OnboardingDraft draft,
    required String accent,
  }) async {
    final json = await api.post('/auth/signup', {
      'name': name,
      'email': email,
      'password': password,
      'workspaceName': draft.workspaceName.trim(),
      'businessType': draft.businessType!.wire,
      'role': draft.role!.wire,
      'currency': draft.currency!,
      'accent': accent,
    });
    return Session.fromJson(json as Map<String, dynamic>);
  }

  Future<Session> signIn({
    required String email,
    required String password,
  }) async {
    final json = await api.post('/auth/login', {
      'email': email,
      'password': password,
    });
    return Session.fromJson(json as Map<String, dynamic>);
  }

  Future<({User user, List<Workspace> workspaces})> me() async {
    final json = await api.get('/me') as Map<String, dynamic>;
    return (
      user: User.fromJson(json['user'] as Map<String, dynamic>),
      workspaces: [
        for (final w in json['workspaces'] as List<dynamic>)
          Workspace.fromJson(w as Map<String, dynamic>),
      ],
    );
  }

  Future<void> revokeSessions() => api.post('/me/sessions/revoke');
}
