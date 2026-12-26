import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:smart_parking_app/features/nearby_parking_lots/domain/parking_lot_summary.dart';
import 'package:smart_parking_app/features/parking_lot_details/presentation/parking_lot_detail_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/main.dart';
import 'package:smart_parking_app/shared/firebase/firebase_auth_boundary.dart';

import '../../helpers/fake_auth.dart';

void main() {
  testWidgets('login actions remain available on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = FakeAuth();
    addTearDown(auth.changes.close);

    await tester.pumpWidget(SmartParkingApp(auth: auth));
    await tester.pumpAndSettle();
    expect(find.text('Google로 계속하기'), findsOneWidget);
    expect(find.text('Apple로 계속하기'), findsOneWidget);
  });

  testWidgets('Google sign-in waits for the service before showing home', (
    tester,
  ) async {
    final auth = FakeAuth();
    final verification = Completer<void>();
    addTearDown(auth.changes.close);
    await tester.pumpWidget(
      SmartParkingApp(
        auth: auth,
        verifyUser: () => verification.future,
        loadActiveLocation: () async => null,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Google로 계속하기'));
    await tester.pump();
    await tester.pump();
    expect(auth.provider, LoginProvider.google);
    expect(find.text('안녕하세요, 운전자님'), findsNothing);

    verification.complete();
    await tester.pumpAndSettle();
    expect(find.text('안녕하세요, 운전자님'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '로그아웃'));
    await tester.pumpAndSettle();
    expect(find.text('Google로 계속하기'), findsOneWidget);
  });

  testWidgets('sign-out disposes the protected detail route and its data', (
    tester,
  ) async {
    final auth = FakeAuth(signedIn: true);
    addTearDown(auth.changes.close);
    await tester.pumpWidget(
      SmartParkingApp(
        auth: auth,
        verifyUser: () async {},
        loadActiveLocation: () async => null,
      ),
    );
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('안녕하세요, 운전자님'))).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const ParkingLotDetailPage(
          summary: ParkingLotSummary(
            id: 'lot',
            name: 'Protected lot',
            address: 'Private result',
            latitude: 37.5,
            longitude: 127,
            distanceMeters: 120,
            realtimeAvailable: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Protected lot'), findsOneWidget);
    await auth.signOut();
    await tester.pumpAndSettle();
    expect(find.byType(ParkingLotDetailPage), findsNothing);
    expect(find.text('Private result'), findsNothing);
    expect(find.text('Google로 계속하기'), findsOneWidget);
    expect(
      Navigator.of(tester.element(find.text('Google로 계속하기'))).canPop(),
      isFalse,
    );
  });

  testWidgets(
    'direct authenticated session change discards old routes and verifies the new account',
    (tester) async {
      final auth = FakeAuth(signedIn: true);
      var verifications = 0;
      addTearDown(auth.changes.close);
      await tester.pumpWidget(
        SmartParkingApp(
          auth: auth,
          loadActiveLocation: () async => null,
          verifyUser: () async {
            verifications++;
          },
        ),
      );
      await tester.pumpAndSettle();
      Navigator.of(tester.element(find.text('안녕하세요, 운전자님'))).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const ParkingLotDetailPage(
            summary: ParkingLotSummary(
              id: 'old-lot',
              name: 'Old account result',
              address: 'Old address',
              latitude: 37.5,
              longitude: 127,
              distanceMeters: 120,
              realtimeAvailable: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Old account result'), findsOneWidget);

      await auth.signIn(LoginProvider.apple);
      await tester.pumpAndSettle();
      expect(find.byType(ParkingLotDetailPage), findsNothing);
      expect(find.text('Old account result'), findsNothing);
      expect(find.text('안녕하세요, 운전자님'), findsOneWidget);
      expect(verifications, 2);
    },
  );

  testWidgets('Apple sign-in reports a disabled account', (tester) async {
    final auth = FakeAuth()
      ..signInError = FirebaseAuthException(code: 'user-disabled');
    addTearDown(auth.changes.close);
    await tester.pumpWidget(SmartParkingApp(auth: auth));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apple로 계속하기'));
    await tester.pumpAndSettle();
    expect(auth.provider, LoginProvider.apple);
    expect(find.text('사용이 중지된 계정입니다.'), findsOneWidget);
  });

  testWidgets('a service verification failure blocks home and can be retried', (
    tester,
  ) async {
    final auth = FakeAuth(signedIn: true);
    var attempts = 0;
    addTearDown(auth.changes.close);
    await tester.pumpWidget(
      SmartParkingApp(
        auth: auth,
        loadActiveLocation: () async => null,
        verifyUser: () async {
          if (++attempts == 1) throw StateError('Service unavailable');
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('안녕하세요, 운전자님'), findsNothing);
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('안녕하세요, 운전자님'), findsOneWidget);
  });
}
