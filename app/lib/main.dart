import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_core/firebase_core.dart';

import 'features/authentication/presentation/pages/login_page.dart';
import 'features/home/presentation/home_page.dart';
import 'features/saved_parking_location/domain/saved_parking_location.dart';
import 'shared/api/api_client.dart';
import 'shared/api/api_error.dart';
import 'shared/firebase/firebase_auth_boundary.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    await Firebase.initializeApp();
    runApp(SmartParkingApp(auth: FirebaseAuthentication()));
  } catch (_) {
    runApp(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('서비스를 시작하지 못했습니다. 잠시 후 앱을 다시 실행해 주세요.')),
        ),
      ),
    );
  }
}

class SmartParkingApp extends StatefulWidget {
  const SmartParkingApp({
    super.key,
    required this.auth,
    this.verifyUser,
    this.loadActiveLocation,
  });
  final FirebaseAuthBoundary auth;
  final Future<void> Function()? verifyUser;
  final Future<SavedParkingLocation?> Function()? loadActiveLocation;

  @override
  State<SmartParkingApp> createState() => _SmartParkingAppState();
}

class _SmartParkingAppState extends State<SmartParkingApp> {
  late final _authState = widget.auth.authStateChanges();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: _authState,
      builder: (context, snapshot) {
        final session = snapshot.data == true && !snapshot.hasError
            ? widget.auth.sessionId
            : null;
        final authenticated = session != null;
        final Widget home;
        if (snapshot.hasError) {
          home = const Scaffold(
            body: Center(child: Text('인증 상태를 확인하지 못했습니다. 앱을 다시 실행해 주세요.')),
          );
        } else if (!snapshot.hasData) {
          home = const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        } else {
          home = authenticated
              ? _VerifiedHome(
                  auth: widget.auth,
                  verifyUser: widget.verifyUser,
                  loadActiveLocation: widget.loadActiveLocation,
                )
              : LoginPage(auth: widget.auth);
        }
        return ProviderScope(
          key: ValueKey(session),
          child: MaterialApp(
            title: 'Smart Parking',
            theme: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF2563EB),
              ),
            ),
            darkTheme: ThemeData(
              colorScheme: ColorScheme.fromSeed(
                seedColor: const Color(0xFF2563EB),
                brightness: Brightness.dark,
              ),
              scaffoldBackgroundColor: const Color(0xFF111827),
            ),
            themeMode: ThemeMode.system,
            home: home,
          ),
        );
      },
    );
  }
}

class _VerifiedHome extends StatefulWidget {
  const _VerifiedHome({
    required this.auth,
    required this.verifyUser,
    required this.loadActiveLocation,
  });

  final FirebaseAuthBoundary auth;
  final Future<void> Function()? verifyUser;
  final Future<SavedParkingLocation?> Function()? loadActiveLocation;

  @override
  State<_VerifiedHome> createState() => _VerifiedHomeState();
}

class _VerifiedHomeState extends State<_VerifiedHome> {
  late Future<void> _verification = _verify();

  Future<void> _verify() async {
    final verifyUser = widget.verifyUser;
    if (verifyUser != null) {
      await verifyUser();
      return;
    }

    final client = createApiClient(widget.auth);
    try {
      await client.get<dynamic>('/me');
    } finally {
      client.close();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _verification,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(ApiError.message(snapshot.error!, '서버에서 계정을 확인하지 못했습니다.')),
                  TextButton(
                    onPressed: () {
                      final verification = _verify();
                      setState(() {
                        _verification = verification;
                      });
                    },
                    child: const Text('다시 시도'),
                  ),
                  TextButton(
                    onPressed: () async {
                      try {
                        await widget.auth.signOut();
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('로그아웃하지 못했습니다.')),
                          );
                        }
                      }
                    },
                    child: const Text('로그아웃'),
                  ),
                ],
              ),
            ),
          );
        }
        return HomePage(
          auth: widget.auth,
          loadActiveLocation: widget.loadActiveLocation,
        );
      },
    );
  }
}
