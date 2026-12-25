import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:recall_nest/api.dart';
import 'package:recall_nest/library.dart';
import 'package:recall_nest/reels.dart';

http.Response success(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode({'status': 'success', 'data': data})),
  200,
);

http.Response unexpectedRequest() =>
    http.Response('{"detail":"Unexpected test request"}', 404);

class TestReelPicker extends Fake implements ImagePicker {
  @override
  Future<XFile?> pickVideo({
    required ImageSource source,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    Duration? maxDuration,
  }) async => XFile.fromData(
    Uint8List.fromList([1, 2, 3]),
    path: 'reel.mp4',
    name: 'reel.mp4',
  );
}

void main() {
  testWidgets('Marks, clears and opens notifications by reference type', (
    tester,
  ) async {
    final notifications = <Json>[
      {
        'id': 1,
        'message': 'Có trả lời công thức',
        'type': 'COMMENT',
        'reference_type': 'recipe',
        'reference_id': 7,
        'is_read': false,
      },
      {
        'id': 2,
        'message': 'Có trả lời Reels',
        'type': 'COMMENT',
        'reference_type': 'reel',
        'reference_id': 8,
        'is_read': true,
      },
      {
        'id': 3,
        'message': 'Có người theo dõi mới',
        'reference_type': 'user',
        'reference_id': 9,
        'is_read': true,
      },
    ];
    final markRequests = <String>[];
    final api = Api(
      client: MockClient((request) async {
        switch ((request.method, request.url.path)) {
          case ('GET', '/api/notifications'):
            return success(notifications);
          case ('PUT', '/api/notifications/1/read'):
            final read = request.url.queryParameters['is_read']!;
            markRequests.add(read);
            notifications.first['is_read'] = read == 'true';
            return success({});
          case ('DELETE', '/api/notifications/1'):
            notifications.removeWhere((item) => item['id'] == 1);
            return success({});
          case ('GET', '/api/recipes/7'):
            return success({
              'id': 7,
              'title': 'Canh bí',
              'comments': [
                {'id': 41, 'content': 'Bình luận canh bí'},
              ],
            });
          case ('GET', '/api/reels/8'):
            return success({'db_id': 8, 'caption': 'Video bí đỏ'});
          case ('GET', '/api/reels/8/comments'):
            return success([
              {'id': 42, 'content': 'Bình luận video bí đỏ'},
            ]);
          case ('GET', '/api/auth/me'):
            return success({'id': 4});
          case ('GET', '/api/users/9/profile'):
            return success({'id': 9, 'name': 'Đầu bếp Nhi'});
        }
        return unexpectedRequest();
      }),
    );
    addTearDown(api.close);
    await tester.pumpWidget(
      MaterialApp(home: NotificationsPage(api: api, userId: null)),
    );
    await tester.pumpAndSettle();

    for (final entry in {
      'Có trả lời công thức': 'Bình luận canh bí',
      'Có trả lời Reels': 'Bình luận video bí đỏ',
      'Có người theo dõi mới': 'Đầu bếp Nhi',
    }.entries) {
      await tester.tap(find.text(entry.key));
      await tester.pumpAndSettle();
      expect(find.text(entry.value), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      if (entry.key == 'Có trả lời Reels') {
        expect(find.text('Video bí đỏ'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();
      }
    }
    expect(markRequests, ['true']);

    final menu = find.descendant(
      of: find.widgetWithText(ListTile, 'Có trả lời công thức'),
      matching: find.byTooltip('Tùy chọn thông báo'),
    );
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đánh dấu chưa đọc'));
    await tester.pumpAndSettle();
    expect(markRequests, ['true', 'false']);

    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xóa'));
    await tester.pumpAndSettle();
    expect(find.text('Có trả lời công thức'), findsNothing);
  });

  testWidgets('Saves the changed notification preference', (tester) async {
    Json? changes;
    final api = Api(
      client: MockClient((request) async {
        if (request.url.path != '/api/notifications/settings') {
          return unexpectedRequest();
        }
        if (request.method == 'PUT') {
          final update = jsonDecode(request.body) as Json;
          changes = update;
          return success(update);
        }
        return success({'comment_enabled': true});
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(home: NotificationSettingsPage(api: api)),
    );
    await tester.pumpAndSettle();
    final setting = find.widgetWithText(SwitchListTile, 'Bình luận');
    expect(tester.widget<SwitchListTile>(setting).value, isTrue);
    await tester.tap(setting);
    await tester.pumpAndSettle();
    expect(changes, {'comment_enabled': false});
    expect(tester.widget<SwitchListTile>(setting).value, isFalse);
  });

  testWidgets('Opens the linked recipe and chef from a reel', (tester) async {
    final api = Api(
      client: MockClient((request) async {
        return switch (request.url.path) {
          '/api/reels' => success([
            {
              'db_id': 8,
              'caption': 'Cách nấu canh bí',
              'author': {'id': 9, 'name': 'Bếp Nhi'},
              'recipe': {'id': 7, 'title': 'Canh bí'},
            },
          ]),
          '/api/recipes/7' => success({'id': 7, 'title': 'Canh bí'}),
          '/api/users/9/profile' => success({'id': 9, 'name': 'Bếp Nhi'}),
          _ => unexpectedRequest(),
        };
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(MaterialApp(home: ReelsPage(api: api)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xem công thức'));
    await tester.pumpAndSettle();
    expect(find.text('Chi tiết công thức'), findsOneWidget);
    expect(find.text('Canh bí'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Bếp Nhi'));
    await tester.pumpAndSettle();
    expect(find.text('Hồ sơ đầu bếp'), findsOneWidget);
    expect(find.text('Bếp Nhi'), findsOneWidget);
  });

  testWidgets('Publishes from the bottom sheet with the selected recipe', (
    tester,
  ) async {
    http.Request? upload;
    final api = Api(
      client: MockClient((request) async {
        if (request.url.path == '/api/reels') return success([]);
        if (request.url.path == '/api/recipes/list') {
          return http.Response('[{"id":7,"title":"Canh bi"}]', 200);
        }
        if (request.url.path == '/api/reels/upload') {
          upload = request;
          return success({'db_id': 8});
        }
        return unexpectedRequest();
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: ReelsPage(api: api, imagePicker: TestReelPicker()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Đăng video'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    expect(find.text('Tạo video Reels'), findsOneWidget);
    await tester.tap(find.text('Chọn video'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Canh bi').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Đăng video'));
    await tester.pumpAndSettle();
    expect(upload?.method, 'POST');
    expect(find.byType(BottomSheet), findsNothing);
    expect(
      utf8.decode(upload!.bodyBytes),
      contains('name="recipe_id"\r\n\r\n7'),
    );
  });
}
