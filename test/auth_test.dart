import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:recall_nest/api.dart';
import 'package:recall_nest/main.dart';

http.Response jsonResponse(Object data, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), status);

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  testWidgets('Registers, signs in and restores the session after reopening', (
    tester,
  ) async {
    final requests = <http.Request>[];
    final api = Api(
      client: MockClient((request) async {
        requests.add(request);
        return switch (request.url.path) {
          '/api/auth/register' ||
          '/api/auth/login' => jsonResponse({'access_token': 'test-token'}),
          '/api/auth/me' => jsonResponse({
            'username': 'bepnha',
            'full_name': 'Bếp nhà',
          }),
          _ => jsonResponse({'status': 'success', 'data': []}),
        };
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(RecallNest(api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đăng ký'));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'bepnha');
    await tester.enterText(fields.at(1), 'matkhau');
    await tester.enterText(fields.at(2), 'khongkhop');
    final register = find.widgetWithText(FilledButton, 'Tạo tài khoản');
    await tester.ensureVisible(register);
    await tester.tap(register);
    await tester.pumpAndSettle();
    expect(find.text('Mật khẩu xác nhận chưa khớp.'), findsOneWidget);
    expect(requests, isEmpty);

    await tester.enterText(fields.at(2), 'matkhau');
    await tester.tap(register);
    await tester.pumpAndSettle();
    final registration = requests.single;
    expect(registration.url.path, '/api/auth/register');
    expect(registration.method, 'POST');
    expect(jsonDecode(registration.body), {
      'username': 'bepnha',
      'password': 'matkhau',
    });
    expect(await const FlutterSecureStorage().readAll(), isEmpty);

    await tester.enterText(fields.at(0), 'bepnha');
    await tester.enterText(fields.at(1), 'matkhau');
    final login = find.widgetWithText(FilledButton, 'Đăng nhập');
    await tester.ensureVisible(login);
    await tester.tap(login);
    await tester.pumpAndSettle();

    final loginRequest = requests.singleWhere(
      (request) => request.url.path == '/api/auth/login',
    );
    expect(loginRequest.method, 'POST');
    expect(loginRequest.bodyFields, {
      'username': 'bepnha',
      'password': 'matkhau',
    });
    expect(find.text('Bếp nhà'), findsOneWidget);
    expect(
      (await const FlutterSecureStorage().readAll()).values,
      contains('test-token'),
    );

    final previousRequests = requests.length;
    await tester.pumpWidget(
      RecallNest(key: const ValueKey('reopened'), api: api),
    );
    await tester.pumpAndSettle();
    final restoredRequest = requests.skip(previousRequests).first;
    expect(restoredRequest.url.path, '/api/auth/me');
    expect(restoredRequest.headers['authorization'], 'Bearer test-token');
    expect(find.text('Bếp nhà'), findsOneWidget);
  });

  testWidgets('Returns from a protected screen to sign-in on a 401', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({
      'food_ai_token': 'expired-token',
    });
    final api = Api(
      client: MockClient((request) async {
        return switch (request.url.path) {
          '/api/auth/me' => jsonResponse({'id': 1, 'username': 'bepnha'}),
          '/api/search/recipes' => jsonResponse({
            'message': 'Unauthorized',
          }, 401),
          _ => jsonResponse({'status': 'success', 'data': []}),
        };
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(RecallNest(api: api));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tìm món ăn, nguyên liệu hoặc đầu bếp'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'bí');
    await tester.tap(find.byTooltip('Tìm kiếm'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Đăng nhập'), findsOneWidget);
    expect(find.byTooltip('Tìm kiếm'), findsNothing);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
  });

  test('Clears rejected or signed-out sessions and preserves them on server errors', () async {
    var profileStatus = 200;
    final api = Api(
      client: MockClient((request) async {
        if (request.url.path == '/api/auth/login') {
          return jsonResponse({'access_token': 'test-token'});
        }
        return profileStatus == 200
            ? jsonResponse({'username': 'bepnha'})
            : jsonResponse({
                'message': 'Tạm thời không tải được hồ sơ',
              }, profileStatus);
      }),
    );
    addTearDown(api.close);

    await api.signIn('bepnha', 'matkhau');
    profileStatus = 503;
    await expectLater(api.restore(), throwsA(isA<ApiException>()));
    expect(
      (await const FlutterSecureStorage().readAll()).values,
      contains('test-token'),
    );

    profileStatus = 401;
    expect(await api.restore(), isNull);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);

    profileStatus = 200;
    await api.signIn('bepnha', 'matkhau');
    await api.signOut();
    expect(await api.restore(), isNull);
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
  });
}
