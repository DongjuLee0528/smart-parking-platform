import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

enum LoginProvider { google, apple }

abstract interface class FirebaseAuthBoundary {
  Stream<bool> authStateChanges();
  Object? get sessionId;
  Future<void> signIn(LoginProvider provider);
  Future<void> signOut();
  Future<String?> getIdToken({bool forceRefresh = false});
}

class FirebaseAuthentication implements FirebaseAuthBoundary {
  FirebaseAuth get _auth => FirebaseAuth.instance;
  Future<void>? _googleInitialization;

  // The app and API client share the same Firebase login, even when they
  // access it through different boundary instances.
  static String? _sessionUid;
  static Object _session = Object();

  static Object? _sessionFor(String? uid) {
    if (_sessionUid != uid) {
      _sessionUid = uid;
      _session = Object();
    }
    return uid == null ? null : _session;
  }

  @override
  Object? get sessionId => _sessionFor(_auth.currentUser?.uid);

  @override
  Stream<bool> authStateChanges() =>
      _auth.authStateChanges().map((user) {
        _sessionFor(user?.uid);
        return user != null;
      });

  @override
  Future<void> signIn(LoginProvider provider) async {
    _session = Object();
    if (provider == LoginProvider.apple) {
      await _auth.signInWithProvider(AppleAuthProvider());
      return;
    }

    const clientId = String.fromEnvironment('GOOGLE_SIGN_IN_CLIENT_ID');
    const serverClientId =
        String.fromEnvironment('GOOGLE_SIGN_IN_SERVER_CLIENT_ID');
    final google = GoogleSignIn.instance;
    final initialization = (_googleInitialization ??= google.initialize(
      clientId: clientId.isEmpty ? null : clientId,
      serverClientId: serverClientId.isEmpty ? null : serverClientId,
    ));
    try {
      await initialization;
    } catch (_) {
      if (identical(_googleInitialization, initialization)) {
        _googleInitialization = null;
      }
      rethrow;
    }
    final account = await google.authenticate();
    final token = account.authentication.idToken;
    if (token == null || token.isEmpty) {
      throw StateError('Google did not return an ID token.');
    }
    await _auth.signInWithCredential(GoogleAuthProvider.credential(idToken: token));
  }

  @override
  Future<void> signOut() async {
    final googleSession = _auth.currentUser?.providerData
            .any((provider) => provider.providerId == 'google.com') ??
        false;
    _session = Object();
    await _auth.signOut();
    if (googleSession) {
      await GoogleSignIn.instance.signOut();
    }
  }

  @override
  Future<String?> getIdToken({bool forceRefresh = false}) async =>
      _auth.currentUser?.getIdToken(forceRefresh);
}
