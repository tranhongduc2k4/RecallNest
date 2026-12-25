import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:recall_nest/api.dart';
import 'package:recall_nest/library.dart';
import 'package:recall_nest/recipes.dart';

http.Response jsonResponse(Object data, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), status);

http.Response success(Object data) =>
    jsonResponse({'status': 'success', 'data': data});

Future<void> saveDialog(WidgetTester tester, String text) async {
  await tester.enterText(find.byType(TextField), text);
  await tester.tap(find.widgetWithText(FilledButton, 'Lưu'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('Un-saves selected recipes without opening their detail', (
    tester,
  ) async {
    var removed = <int>[];
    final api = Api(
      client: MockClient((request) async {
        switch ((request.method, request.url.path)) {
          case ('GET', '/api/recipes/list'):
            return jsonResponse([]);
          case ('GET', '/api/collections/recipes/all'):
            return jsonResponse([
              for (var id = 1; id <= 3; id++)
                if (!removed.contains(id)) {'id': id, 'title': 'Món $id'},
            ]);
          case ('POST', '/api/collections/recipes/unsave'):
            final body = jsonDecode(request.body) as Json;
            removed = List<int>.from(body['recipe_ids'] as List);
            return http.Response('', 204);
          default:
            return jsonResponse({'detail': 'Unexpected test request'}, 404);
        }
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(MaterialApp(home: NotebookPage(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đã lưu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chọn món'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Món 1'));
    await tester.tap(find.text('Món 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bỏ lưu (2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
    await tester.pumpAndSettle();
    expect(removed, [1, 2]);
    expect(find.text('Món 3'), findsOneWidget);
    expect(find.text('Món 1'), findsNothing);
  });

  testWidgets('Creates, renames and deletes a collection from the notebook', (
    tester,
  ) async {
    String? name;
    final api = Api(
      client: MockClient((request) async {
        switch ((request.method, request.url.path)) {
          case ('GET', '/api/recipes/list'):
            return jsonResponse([]);
          case ('GET', '/api/collections'):
            return jsonResponse([
              if (name != null) {'id': 12, 'name': name, 'recipe_count': 0},
            ]);
          case ('POST', '/api/collections'):
          case ('PUT', '/api/collections/12'):
            name = (jsonDecode(request.body) as Json)['name'] as String;
            return jsonResponse({
              'id': 12,
              'name': name,
            }, request.method == 'POST' ? 201 : 200);
          case ('GET', '/api/collections/12'):
            return jsonResponse({'id': 12, 'name': name, 'recipes': []});
          case ('DELETE', '/api/collections/12'):
            name = null;
            return jsonResponse({});
        }
        return jsonResponse({'detail': 'Unexpected test request'}, 404);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(MaterialApp(home: NotebookPage(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Tạo bộ sưu tập'));
    await tester.pumpAndSettle();
    await saveDialog(tester, 'Món cuối tuần');
    expect(find.text('Món cuối tuần'), findsOneWidget);

    await tester.tap(find.text('Món cuối tuần'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đổi tên'));
    await tester.pumpAndSettle();
    await saveDialog(tester, 'Món gia đình');
    expect(find.text('Món gia đình'), findsOneWidget);

    await tester.tap(find.text('Xóa bộ sưu tập'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Xóa'));
    await tester.pumpAndSettle();
    expect(name, isNull);
    expect(find.text('Bạn chưa có bộ sưu tập.'), findsOneWidget);
  });

  testWidgets('Saves and removes a recipe from its detail screen', (
    tester,
  ) async {
    var saved = false;
    final methods = <String>[];
    final api = Api(
      client: MockClient((request) async {
        switch ((request.method, request.url.path)) {
          case ('GET', '/api/recipes/7'):
            return success({'id': 7, 'title': 'Canh bí'});
          case ('GET', '/api/collections'):
            return jsonResponse([
              {'id': 12, 'name': 'Món gia đình'},
            ]);
          case ('GET', '/api/collections/by-recipe/7'):
            return jsonResponse({
              'collection_ids': [if (saved) 12],
            });
          case ('POST' || 'DELETE', '/api/collections/12/recipes/7'):
            methods.add(request.method);
            saved = request.method == 'POST';
            return jsonResponse({});
        }
        return jsonResponse({'detail': 'Unexpected test request'}, 404);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(MaterialApp(home: RecipePage(api: api, id: 7)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    final collection = find.byType(CheckboxListTile);
    expect(tester.widget<CheckboxListTile>(collection).value, isFalse);
    await tester.tap(collection);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(collection).value, isTrue);
    await tester.tap(collection);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(collection).value, isFalse);
    expect(methods, ['POST', 'DELETE']);
  });

  testWidgets('Updates the owner profile and clears its bio', (tester) async {
    final profile = <String, dynamic>{
      'id': 1,
      'username': 'bepnha',
      'full_name': 'Bếp nhà',
      'bio': 'Thích nấu ăn',
    };
    final api = Api(
      client: MockClient((request) async {
        if (request.method == 'PUT' &&
            request.url.path == '/api/auth/me/update') {
          profile.addAll(jsonDecode(request.body) as Json);
          return success({});
        }
        if (request.method == 'GET' && request.url.path == '/api/auth/me') {
          return jsonResponse(profile);
        }
        return jsonResponse({'detail': 'Unexpected test request'}, 404);
      }),
    );
    addTearDown(api.close);
    Json? changed;

    await tester.pumpWidget(
      MaterialApp(
        home: ProfilePage(api: api, onChanged: (profile) => changed = profile),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đổi tên'));
    await tester.pumpAndSettle();
    await saveDialog(tester, 'Bếp gia đình');
    expect(find.text('Bếp gia đình'), findsOneWidget);
    expect(changed?['full_name'], 'Bếp gia đình');

    await tester.tap(find.text('Sửa giới thiệu'));
    await tester.pumpAndSettle();
    await saveDialog(tester, '');
    expect(profile['bio'], '');
    expect(find.text('Thích nấu ăn'), findsNothing);
  });

  testWidgets('Follows and unfollows a chef opened from a recipe', (
    tester,
  ) async {
    var following = false;
    final requests = <String>[];
    final api = Api(
      client: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}');
        switch ((request.method, request.url.path)) {
          case ('GET', '/api/recipes/7'):
            return success({
              'id': 7,
              'title': 'Canh bí',
              'author': {'id': 42, 'name': 'Đầu bếp An'},
            });
          case ('GET', '/api/users/42/profile'):
            return success({
              'id': 42,
              'full_name': 'Đầu bếp An',
              'is_following': following,
              'follower_count': following ? 1 : 0,
            });
          case ('POST' || 'DELETE', '/api/users/42/follow'):
            following = request.method == 'POST';
            return success({});
        }
        return jsonResponse({'detail': 'Unexpected test request'}, 404);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(MaterialApp(home: RecipePage(api: api, id: 7)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đầu bếp An'));
    await tester.pumpAndSettle();
    expect(find.text('Hồ sơ đầu bếp'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Theo dõi'));
    await tester.pumpAndSettle();
    expect(find.text('1 người theo dõi'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Đang theo dõi'));
    await tester.pumpAndSettle();
    expect(find.text('0 người theo dõi'), findsOneWidget);
    expect(
      requests,
      containsAllInOrder([
        'GET /api/users/42/profile',
        'POST /api/users/42/follow',
        'DELETE /api/users/42/follow',
      ]),
    );
  });
}
