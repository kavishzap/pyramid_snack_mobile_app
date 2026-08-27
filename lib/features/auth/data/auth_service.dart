import 'package:supabase_flutter/supabase_flutter.dart';

import 'local_user_service.dart';
import '../../company/data/company_service.dart';
import '../../order/data/gl_accounts_service.dart';

class AuthService {
  AuthService({
    SupabaseClient? client,
    LocalUserService? localUserService,
    CompanyService? companyService,
    GlAccountsService? glAccountsService,
  })  : _client = client ?? Supabase.instance.client,
        _localUserService = localUserService ?? LocalUserService(),
        _companyService = companyService ?? CompanyService(),
        _glAccountsService = glAccountsService ?? GlAccountsService();

  final SupabaseClient _client;
  final LocalUserService _localUserService;
  final CompanyService _companyService;
  final GlAccountsService _glAccountsService;

  CompanyService get companyService => _companyService;

  GlAccountsService get glAccountsService => _glAccountsService;

  LocalUserService get localUserService => _localUserService;

  User? get currentUser => _client.auth.currentUser;

  Session? get currentSession => _client.auth.currentSession;

  bool get isAuthenticated => currentSession != null;

  Stream<AuthState> get authStateChanges => _client.auth.onAuthStateChange;

  String? get userId => currentUser?.id;

  String? get userEmail => currentUser?.email;

  /// Refreshes an expired access token using the stored refresh token.
  /// Supabase persists the refresh token on-device; staff should not need
  /// to re-enter email/password until the refresh token expires (configured
  /// in your Supabase project, often weeks or months for kiosk/tablet use).
  Future<bool> ensureValidSession() async {
    final session = currentSession;
    if (session == null) {
      return _tryRefreshSession();
    }

    final expiresAt = session.expiresAt;
    if (expiresAt == null) return true;

    final expiry = DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000);
    final refreshThreshold = DateTime.now().add(const Duration(minutes: 5));

    if (expiry.isBefore(refreshThreshold)) {
      return _tryRefreshSession();
    }

    return true;
  }

  Future<bool> _tryRefreshSession() async {
    try {
      final response = await _client.auth.refreshSession();
      return response.session != null;
    } on AuthException {
      return currentSession != null;
    } catch (_) {
      return currentSession != null;
    }
  }

  Future<User> signIn({
    required String email,
    required String password,
  }) async {
    final response = await _client.auth.signInWithPassword(
      email: email.trim(),
      password: password,
    );

    final user = response.user;
    if (user == null) {
      throw const AuthException('Sign in failed. Please try again.');
    }

    try {
      final tenant = await _companyService.syncForCurrentUser();
      if (tenant == null) {
        await _client.auth.signOut();
        throw const AuthException(
          'No restaurant is linked to this account. Sign in with the owner email.',
        );
      }

      if (!tenant.isActive) {
        await _client.auth.signOut();
        await _companyService.clearCache();
        throw const AuthException(
          'This restaurant account is inactive.',
        );
      }
    } on AuthException {
      rethrow;
    } on PostgrestException catch (error) {
      await _client.auth.signOut();
      throw AuthException(error.message);
    } catch (_) {
      await _client.auth.signOut();
      throw const AuthException(
        'Could not load restaurant details. Please try again.',
      );
    }

    await _localUserService.saveUser(
      userId: user.id,
      email: user.email ?? email.trim(),
    );

    try {
      await _glAccountsService.syncForCurrentTenant();
    } catch (_) {
      // GL sync is best-effort at sign-in; order posting will retry.
    }

    return user;
  }

  /// Ends the Supabase session. Local MPIN remains for this user unless
  /// [clearLocalUser] is true (full sign-out / switch account).
  Future<void> signOut({bool clearLocalUser = false}) async {
    await _client.auth.signOut();
    if (clearLocalUser) {
      await Future.wait([
        _localUserService.clearUser(),
        _companyService.clearCache(),
        _glAccountsService.clearCache(),
      ]);
    }
  }

  Future<String?> savedEmail() => _localUserService.getSavedEmail();

  Future<String?> savedUserId() => _localUserService.getSavedUserId();

  Future<bool> hasRememberedUser() => _localUserService.hasSavedUser();
}
