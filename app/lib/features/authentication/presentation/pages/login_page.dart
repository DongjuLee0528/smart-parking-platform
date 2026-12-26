import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../../shared/firebase/firebase_auth_boundary.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.auth});
  final FirebaseAuthBoundary auth;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  bool _busy = false;
  String? _error;

  Future<void> _signIn(LoginProvider provider) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.auth.signIn(provider);
    } on GoogleSignInException catch (error) {
      if (mounted && error.code != GoogleSignInExceptionCode.canceled) {
        setState(() => _error = 'Google 로그인에 실패했습니다. 다시 시도해 주세요.');
      }
    } on FirebaseAuthException catch (error) {
      if (!mounted || error.code == 'web-context-canceled') return;
      setState(
        () => _error = switch (error.code) {
          'user-disabled' => '사용이 중지된 계정입니다.',
          'network-request-failed' => '네트워크 연결을 확인하고 다시 시도해 주세요.',
          'account-exists-with-different-credential' =>
            '이전에 사용한 로그인 방식으로 다시 시도해 주세요.',
          _ => '로그인하지 못했습니다. 다시 시도해 주세요.',
        },
      );
    } catch (_) {
      if (mounted) setState(() => _error = '로그인하지 못했습니다. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final foreground = dark ? Colors.white : const Color(0xFF17202A);
    final muted = dark ? const Color(0xFFAAB5C7) : const Color(0xFF6B7280);
    return Scaffold(
      backgroundColor: dark ? const Color(0xFF111827) : const Color(0xFFF7F9FC),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: const Color(0xFF3182F6),
                            borderRadius: BorderRadius.circular(11),
                          ),
                          child: const Text(
                            'P',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 25,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Smart Parking',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: foreground,
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: constraints.maxHeight < 700 ? 20 : 36),
                    Container(
                      height: constraints.maxHeight < 700 ? 210 : 270,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: dark ? const Color(0xFF1E2A3E) : Colors.white,
                        border: Border.all(
                          color: dark
                              ? const Color(0xFF34455F)
                              : const Color(0xFFE5E9F0),
                        ),
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: dark
                              ? const Color(0xFF1B4277)
                              : const Color(0xFFE8F2FF),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Center(
                          child: Container(
                            width: 134,
                            height: 134,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: const Color(0xFF3182F6),
                              border: Border.all(
                                color: const Color(0xFFA6CFFF),
                                width: 17,
                              ),
                            ),
                            child: const Text(
                              'P',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 72,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    Text(
                      '주차, 더 가볍게',
                      style: TextStyle(
                        color: foreground,
                        fontSize: 30,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '가까운 주차장을 찾고 내 차 위치까지\n한곳에서 편하게 관리하세요.',
                      style: TextStyle(color: muted, height: 1.5, fontSize: 15),
                    ),
                    SizedBox(height: constraints.maxHeight < 700 ? 24 : 40),
                    SizedBox(
                      height: 54,
                      child: OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _signIn(LoginProvider.google),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                          side: const BorderSide(color: Color(0xFFDCE2EC)),
                        ),
                        icon: const Text(
                          'G',
                          style: TextStyle(
                            color: Color(0xFF4285F4),
                            fontSize: 23,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        label: const Text('Google로 계속하기'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 54,
                      child: FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _signIn(LoginProvider.apple),
                        style: FilledButton.styleFrom(
                          backgroundColor: Colors.black,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.apple),
                        label: const Text('Apple로 계속하기'),
                      ),
                    ),
                    if (_busy) const LinearProgressIndicator(),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            _error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ),
                      ),
                    const SizedBox(height: 26),
                    Text(
                      'Google 또는 Apple 계정으로 안전하게 계속할 수 있어요.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
