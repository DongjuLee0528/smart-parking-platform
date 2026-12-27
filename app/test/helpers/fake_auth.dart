import 'dart:async';
import 'package:smart_parking_app/shared/firebase/firebase_auth_boundary.dart';

class FakeAuth implements FirebaseAuthBoundary {
  FakeAuth({this.signedIn = false});
  bool signedIn;
  Object _session = Object();

  @override
  Object? get sessionId => signedIn ? _session : null;
  LoginProvider? provider;
  Object? signInError;
  bool refreshFails = false;
  String? refreshResult = 'refreshed-token';
  Completer<String?>? deferredRefresh;
  Completer<void>? refreshStarted;
  int refreshes = 0;
  int signOuts = 0;
  String token = 'initial-token';
  final changes = StreamController<bool>.broadcast();

  @override
  Stream<bool> authStateChanges() async* {
    yield signedIn;
    yield* changes.stream;
  }

  @override
  Future<void> signIn(LoginProvider provider) async {
    this.provider = provider;
    if (signInError != null) throw signInError!;
    _session = Object();
    signedIn = true;
    changes.add(true);
  }

  @override
  Future<void> signOut() async {
    signOuts++;
    _session = Object();
    signedIn = false;
    changes.add(false);
  }

  @override
  Future<String?> getIdToken({bool forceRefresh = false}) async {
    if (forceRefresh) {
      refreshes++;
      refreshStarted?.complete();
      if (deferredRefresh != null) return deferredRefresh!.future;
      if (refreshFails) throw StateError('Refresh failed');
      token = refreshResult ?? '';
      return refreshResult;
    }
    return signedIn ? token : null;
  }
}
