import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:recall_nest/api.dart';
import 'package:recall_nest/explore.dart';

http.Response success(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode({'status': 'success', 'data': data})),
  200,
);

void main() {
  testWidgets('Shows highlights, filters by tag and opens the following feed', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(720, 1200);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final requests = <Uri>[];
    final api = Api(
      client: MockClient((request) async {
        final uri = request.url;
        requests.add(uri);
        return switch (uri.path) {
          '/api/users/popular-chefs' => success([
            {'id': 9, 'name': 'Bếp An'},
          ]),
          '/api/recipes/trending' => success([
            {'id': 5, 'title': 'Món thịnh hành'},
          ]),
          '/api/tags/hot' => success([
            {'name': 'Món chay'},
          ]),
          '/api/recipes/explore-grid' => success({
            'items': [
              if (uri.queryParameters['tag'] == 'Món chay')
                {'id': 3, 'title': 'Đậu hũ sốt'}
              else
                {'id': 4, 'title': 'Cơm trứng'},
            ],
          }),
          '/api/recipes/explore-feed' => success({
            'items': [
              {'id': 3, 'title': 'Đậu hũ sốt'},
            ],
          }),
          '/api/recipes/following-feed' => success({
            'items': [
              {'id': 2, 'title': 'Canh của đầu bếp'},
            ],
          }),
          _ => http.Response('{"detail":"Unexpected test request"}', 404),
        };
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: ExplorePage(
          api: api,
          profile: const {'id': 1, 'full_name': 'Bếp nhà'},
          openProfile: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bếp An'), findsOneWidget);
    expect(find.text('Món thịnh hành'), findsOneWidget);
    expect(find.text('Cơm trứng'), findsOneWidget);

    final tag = find.text('#Món chay');
    await tester.ensureVisible(tag);
    await tester.tap(tag);
    await tester.pumpAndSettle();
    expect(find.text('Đậu hũ sốt'), findsOneWidget);
    expect(find.text('Cơm trứng'), findsNothing);
    expect(
      requests
          .where((uri) => uri.path == '/api/recipes/explore-grid')
          .last
          .queryParameters['tag'],
      'Món chay',
    );
    await tester.ensureVisible(find.text('Đậu hũ sốt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đậu hũ sốt'));
    await tester.pumpAndSettle();
    expect(requests.last.path, '/api/recipes/explore-feed');
    expect(requests.last.queryParameters['start_id'], '3');
    expect(requests.last.queryParameters['tag'], 'Món chay');
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Đang theo dõi'));
    await tester.pumpAndSettle();
    expect(find.text('Canh của đầu bếp'), findsOneWidget);
    final following = requests.lastWhere(
      (uri) => uri.path == '/api/recipes/following-feed',
    );
    expect(following.queryParameters, {'limit': '12'});
  });

  testWidgets('Retries only the failed highlight and keeps the feed visible', (
    tester,
  ) async {
    final calls = <String>[];
    var tagsOffline = true;
    final api = Api(
      client: MockClient((request) async {
        final path = request.url.path;
        calls.add(path);
        return switch (path) {
          '/api/tags/hot' when tagsOffline => http.Response(
            '{"detail":"Unavailable"}',
            503,
          ),
          '/api/tags/hot' => success([
            {'name': 'Món chay'},
          ]),
          '/api/recipes/explore-grid' => success({
            'items': [
              {'id': 3, 'title': 'Đậu hũ sốt'},
            ],
          }),
          _ => success([]),
        };
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: ExplorePage(
          api: api,
          profile: const {'full_name': 'Bếp nhà'},
          openProfile: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Hôm nay nấu gì?'), findsOneWidget);
    expect(find.text('Đậu hũ sốt'), findsOneWidget);
    expect(find.text('Không thể tải mục này.'), findsOneWidget);
    final previousCalls = calls.length;

    tagsOffline = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(calls.skip(previousCalls), ['/api/tags/hot']);
    expect(find.text('#Món chay'), findsOneWidget);
    expect(find.text('Đậu hũ sốt'), findsOneWidget);
  });

  testWidgets('Uses the cursor for the next page and stops at zero', (
    tester,
  ) async {
    final requests = <Uri>[];
    final api = Api(
      client: MockClient((request) async {
        final uri = request.url;
        requests.add(uri);
        if (uri.queryParameters['start_id'] == '4') {
          return success({
            'items': [
              {'id': 5, 'title': 'Món đầu'},
              {'id': 1, 'title': 'Món cuối'},
            ],
            'next_cursor': 0,
          });
        }
        return success({
          'items': [
            {'id': 5, 'title': 'Món đầu'},
          ],
          'next_cursor': 4,
        });
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: RecipeFeed(api: api)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem thêm'));
    await tester.pumpAndSettle();
    expect(requests.last.queryParameters['start_id'], '4');
    expect(find.text('Món đầu'), findsOneWidget);
    expect(find.text('Món cuối'), findsOneWidget);
    expect(find.text('Xem thêm'), findsNothing);
  });

  testWidgets('Paginates recipe search and opens a matching chef', (
    tester,
  ) async {
    final requests = <Uri>[];
    final api = Api(
      client: MockClient((request) async {
        final uri = request.url;
        requests.add(uri);
        return switch (uri.path) {
          '/api/search/recipes' => success({
            'items': [
              if (uri.queryParameters['page'] == '1')
                {'id': 1, 'title': 'Canh bí'}
              else
                {'id': 2, 'title': 'Bí xào'},
            ],
            'pagination': {'total_pages': 2},
          }),
          '/api/search/users' => success({
            'items': [
              {'id': 9, 'name': 'Bếp Bí'},
            ],
            'pagination': {'total_pages': 1},
          }),
          '/api/users/9/profile' => success({'id': 9, 'name': 'Bếp Bí'}),
          _ => http.Response('{"detail":"Unexpected test request"}', 404),
        };
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(MaterialApp(home: SearchPage(api: api)));
    await tester.enterText(find.byType(TextField), '  bí  ');
    await tester.tap(find.byTooltip('Tìm kiếm'));
    await tester.pumpAndSettle();
    expect(find.text('Canh bí'), findsOneWidget);
    expect(requests.last.queryParameters, {'q': 'bí', 'page': '1'});

    await tester.tap(find.byTooltip('Trang sau'));
    await tester.pumpAndSettle();
    expect(find.text('Bí xào'), findsOneWidget);
    expect(requests.last.queryParameters, {'q': 'bí', 'page': '2'});

    await tester.tap(find.text('Đầu bếp'));
    await tester.pumpAndSettle();
    expect(requests.last.path, '/api/search/users');
    expect(requests.last.queryParameters, {'q': 'bí', 'page': '1'});
    await tester.tap(find.text('Bếp Bí'));
    await tester.pumpAndSettle();
    expect(find.text('Hồ sơ đầu bếp'), findsOneWidget);
    expect(requests.last.path, '/api/users/9/profile');
  });
}
