import 'dart:async';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smart_parking_app/main.dart';
import 'package:smart_parking_app/shared/api/api_client.dart';
import 'package:smart_parking_app/shared/firebase/firebase_auth_boundary.dart';
import '../../helpers/fake_auth.dart';

class RecordingAdapter implements HttpClientAdapter {
  RecordingAdapter(this.statuses);
  final List<int> statuses;
  final headers = <String?>[];
  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) async {
    headers.add(options.headers['Authorization'] as String?);
    return ResponseBody.fromString('{}', statuses.removeAt(0), headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }
  @override
  void close({bool force = false}) {}
}

class DeferredAdapter implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  final responses = <Completer<ResponseBody>>[];
  Completer<void> _changed = Completer<void>();

  Future<void> waitForRequests(int count) async {
    while (requests.length < count) {
      await _changed.future;
    }
  }

  void respond(int index, int status, {String body = '{}'}) {
    responses[index].complete(ResponseBody.fromString(body, status, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    }));
  }

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? requestStream,
      Future<void>? cancelFuture) {
    requests.add(options);
    final response = Completer<ResponseBody>();
    responses.add(response);
    _changed.complete();
    _changed = Completer<void>();
    return response.future;
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late FakeAuth auth;
  late Dio client;
  setUp(() {
    auth = FakeAuth(signedIn: true);
    client = createApiClient(auth, baseUrl: 'https://service.example/api/v1');
  });
  tearDown(() async {
    client.close();
    await auth.changes.close();
  });
  test('attaches current token and refreshes once after 401', () async {
    final adapter = RecordingAdapter([401, 200]);
    client.httpClientAdapter = adapter;
    expect((await client.get<dynamic>('/vehicles')).statusCode, 200);
    expect(adapter.headers, ['Bearer initial-token', 'Bearer refreshed-token']);
    expect(auth.refreshes, 1);
  });
  test('second 401 signs out without looping', () async {
    final adapter = RecordingAdapter([401, 401]);
    client.httpClientAdapter = adapter;
    await expectLater(client.get<dynamic>('/vehicles'), throwsA(isA<DioException>()));
    expect(adapter.headers.length, 2);
    expect(auth.refreshes, 1);
    expect(auth.signOuts, 1);
  });
  test('failed refresh keeps the session and allows a later retry', () async {
    auth.refreshFails = true;
    final adapter = RecordingAdapter([401, 401, 200]);
    client.httpClientAdapter = adapter;
    await expectLater(client.get<dynamic>('/vehicles'), throwsA(
      isA<DioException>()
          .having((error) => error.response, 'response', isNull)
          .having((error) => error.error, 'cause', isA<StateError>()),
    ));
    expect(adapter.headers.length, 1);
    expect(auth.signOuts, 0);
    expect(auth.signedIn, isTrue);
    auth.refreshFails = false;
    expect((await client.get<dynamic>('/vehicles')).statusCode, 200);
    expect(auth.refreshes, 2);
    expect(auth.signOuts, 0);
  });
  for (final refreshedToken in <String?>[null, '']) {
    test('empty refresh token signs out without retrying: $refreshedToken', () async {
      auth.refreshResult = refreshedToken;
      final adapter = RecordingAdapter([401]);
      client.httpClientAdapter = adapter;
      await expectLater(client.get<dynamic>('/vehicles'), throwsA(isA<DioException>()));
      expect(adapter.headers.length, 1);
      expect(auth.signOuts, 1);
      expect(auth.signedIn, isFalse);
    });
  }
  test('old successful response is discarded after switching sessions', () async {
    final adapter = DeferredAdapter();
    client.httpClientAdapter = adapter;
    final old = client.get<dynamic>('/vehicles');
    final oldResult = expectLater(old, throwsA(isA<DioException>()));
    await adapter.waitForRequests(1);

    await auth.signOut();
    await auth.signIn(LoginProvider.apple);
    auth.token = 'new-token';
    final current = client.get<dynamic>('/vehicles');
    await adapter.waitForRequests(2);
    adapter.respond(0, 200, body: '{"owner":"old"}');
    adapter.respond(1, 200, body: '{"owner":"new"}');
    await oldResult;
    expect((await current).data['owner'], 'new');
    expect(adapter.requests[1].headers['Authorization'], 'Bearer new-token');
    expect(auth.signOuts, 1);
    expect(auth.signedIn, isTrue);
  });

  test('concurrent old 401 responses cannot refresh or sign out a new session', () async {
    final adapter = DeferredAdapter();
    client.httpClientAdapter = adapter;
    final first = expectLater(client.get<dynamic>('/vehicles'), throwsA(isA<DioException>()));
    final second = expectLater(client.get<dynamic>('/parking-lots'), throwsA(isA<DioException>()));
    await adapter.waitForRequests(2);

    await auth.signOut();
    await auth.signIn(LoginProvider.google);
    auth.token = 'new-token';
    final current = client.get<dynamic>('/vehicles');
    await adapter.waitForRequests(3);
    adapter.respond(0, 401);
    adapter.respond(1, 401);
    adapter.respond(2, 200);
    await Future.wait([first, second, current]);
    expect(adapter.requests.length, 3);
    expect(auth.refreshes, 0);
    expect(auth.signOuts, 1);
    expect(auth.signedIn, isTrue);
  });

  test('failed refresh from a previous session cannot sign out the current session', () async {
    final adapter = DeferredAdapter();
    auth.deferredRefresh = Completer<String?>();
    auth.refreshStarted = Completer<void>();
    client.httpClientAdapter = adapter;
    final oldResult = expectLater(client.get<dynamic>('/vehicles'), throwsA(isA<DioException>()));
    await adapter.waitForRequests(1);
    adapter.respond(0, 401);
    await auth.refreshStarted!.future;

    await auth.signOut();
    await auth.signIn(LoginProvider.apple);
    auth.deferredRefresh!.completeError(StateError('Old refresh failed'));
    await oldResult;
    expect(auth.signOuts, 1);
    expect(auth.signedIn, isTrue);
    expect(adapter.requests.length, 1);
  });

  test('successful refresh from a previous session cannot retry under a new account', () async {
    final adapter = DeferredAdapter();
    auth.deferredRefresh = Completer<String?>();
    auth.refreshStarted = Completer<void>();
    client.httpClientAdapter = adapter;
    final oldResult = expectLater(client.get<dynamic>('/vehicles'), throwsA(isA<DioException>()));
    await adapter.waitForRequests(1);
    adapter.respond(0, 401);
    await auth.refreshStarted!.future;

    await auth.signOut();
    await auth.signIn(LoginProvider.apple);
    auth.deferredRefresh!.complete('old-refreshed-token');
    await oldResult;
    expect(adapter.requests.length, 1);
    expect(auth.signOuts, 1);
    expect(auth.signedIn, isTrue);
  });

  test('delayed retry 401 cannot log out a new session', () async {
    final adapter = DeferredAdapter();
    client.httpClientAdapter = adapter;
    final oldResult = expectLater(client.get<dynamic>('/vehicles'), throwsA(isA<DioException>()));
    await adapter.waitForRequests(1);
    adapter.respond(0, 401);
    await adapter.waitForRequests(2);

    await auth.signOut();
    await auth.signIn(LoginProvider.google);
    adapter.respond(1, 401);
    await oldResult;
    expect(auth.refreshes, 1);
    expect(auth.signOuts, 1);
    expect(auth.signedIn, isTrue);
  });

  test('concurrent 401 retries in one session sign out only once on repeated rejection', () async {
    final adapter = DeferredAdapter();
    client.httpClientAdapter = adapter;
    final first = expectLater(client.get<dynamic>('/vehicles'), throwsA(isA<DioException>()));
    final second = expectLater(client.get<dynamic>('/parking-lots'), throwsA(isA<DioException>()));
    await adapter.waitForRequests(2);
    adapter.respond(0, 401);
    adapter.respond(1, 401);
    await adapter.waitForRequests(4);
    adapter.respond(2, 401);
    adapter.respond(3, 401);
    await Future.wait([first, second]);
    expect(adapter.requests.length, 4);
    expect(auth.refreshes, 2);
    expect(auth.signOuts, 1);
    expect(auth.signedIn, isFalse);
  });

  test('403 does not refresh or sign out', () async {
    client.httpClientAdapter = RecordingAdapter([403]);
    await expectLater(client.get<dynamic>('/vehicles'), throwsA(
      isA<DioException>().having((error) => error.response?.statusCode, 'status', 403),
    ));
    expect(auth.refreshes, 0);
    expect(auth.signOuts, 0);
  });
  testWidgets('a repeated 401 closes the protected home and shows login', (tester) async {
    client.httpClientAdapter = RecordingAdapter([401, 401]);
    await tester.pumpWidget(SmartParkingApp(
      auth: auth,
      verifyUser: () async {},
      loadActiveLocation: () async => null,
    ));
    await tester.pumpAndSettle();
    expect(find.text('안녕하세요, 운전자님'), findsOneWidget);

    await tester.runAsync(() async {
      await expectLater(client.get<dynamic>('/vehicles'), throwsA(isA<DioException>()));
    });
    await tester.pumpAndSettle();
    expect(find.text('안녕하세요, 운전자님'), findsNothing);
    expect(find.text('Google로 계속하기'), findsOneWidget);
  });
  test('rejects other origins before sending any token', () async {
    final adapter = RecordingAdapter([200]);
    client.httpClientAdapter = adapter;
    await expectLater(client.get<dynamic>('https://other.example/api/v1'),
        throwsA(isA<DioException>()));
    expect(adapter.headers, isEmpty);
  });
}
