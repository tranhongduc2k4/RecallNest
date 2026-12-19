import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:recall_nest/api.dart';
import 'package:recall_nest/main.dart';

void main() {
  testWidgets('Signs in with the FoodAI API and reads wrapped explore data', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({});
    final requested = <String>[];
    http.Request? loginRequest;
    final authenticated = <String?>[];
    final client = MockClient((request) async {
      final path = request.url.path;
      requested.add(path);
      if (path == '/api/auth/login') {
        loginRequest = request;
        return http.Response('{"access_token":"test-token"}', 200);
      }
      authenticated.add(request.headers['authorization']);
      final Object body = switch (path) {
        '/api/auth/me' => {
          'id': 1,
          'username': 'bepnha',
          'full_name': 'Bếp nhà',
        },
        '/api/recipes/explore-feed' => {
          'status': 'success',
          'data': {
            'items': [
              {'id': 2, 'title': 'Canh cà chua'},
            ],
            'next_cursor': null,
          },
        },
        _ => {'status': 'success', 'data': []},
      };
      return http.Response.bytes(utf8.encode(jsonEncode(body)), 200);
    });
    final api = Api(client: client);
    addTearDown(api.close);
    await tester.pumpWidget(RecallNest(api: api));
    await tester.pumpAndSettle();

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'bepnha');
    await tester.enterText(fields.at(1), 'matkhau');
    final submit = find.widgetWithText(FilledButton, 'Đăng nhập');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(requested, contains('/api/recipes/explore-feed'));
    expect(loginRequest?.method, 'POST');
    expect(loginRequest?.bodyFields, {
      'username': 'bepnha',
      'password': 'matkhau',
    });
    expect(authenticated, everyElement('Bearer test-token'));
    expect(find.text('Bếp nhà'), findsOneWidget, reason: requested.join(', '));
    expect(find.text('Canh cà chua'), findsOneWidget);
    expect(find.text('Reels'), findsOneWidget);
  });
}
