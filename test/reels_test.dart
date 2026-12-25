import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:recall_nest/api.dart';
import 'package:recall_nest/reels.dart';

http.Response success(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode({'status': 'success', 'data': data})),
  200,
);

void main() {
  testWidgets('Swipes reels, likes a video and posts a comment', (
    tester,
  ) async {
    final requests = <String>[];
    final comments = <Json>[];
    final api = Api(
      client: MockClient((request) async {
        requests.add('${request.method} ${request.url.path}');
        switch ((request.method, request.url.path)) {
          case ('GET', '/api/reels'):
            return success([
              {'db_id': 1, 'caption': 'Cơm rang'},
              {
                'db_id': 2,
                'caption': 'Canh chua',
                'musicTrack': 'Âm thanh gốc - Bếp nhà',
                'likesCount': 0,
                'author': {'db_id': 9, 'isSelf': false, 'isFollowing': false},
              },
            ]);
          case ('POST' || 'DELETE', '/api/users/9/follow'):
            return success({});
          case ('POST', '/api/reels/2/like'):
            return success({'isLiked': true});
          case ('POST', '/api/reels/2/comments'):
            final content = (jsonDecode(request.body) as Json)['content'];
            comments.add({
              'id': 1,
              'content': content,
              'user': {'name': 'Bếp nhà'},
            });
            return success(comments.last);
          case ('GET', '/api/reels/2/comments'):
            return success(comments);
        }
        return http.Response('{"detail":"Unexpected test request"}', 404);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(MaterialApp(home: ReelsPage(api: api)));
    await tester.pumpAndSettle();
    expect(find.text('Cơm rang'), findsOneWidget);
    expect(find.byType(AppBar), findsNothing);
    expect(find.text('Reels'), findsOneWidget);

    final feed = find.byType(PageView);
    await tester.drag(feed, const Offset(0, -450));
    await tester.pumpAndSettle();
    expect(find.text('Canh chua'), findsOneWidget);
    expect(find.text('Âm thanh gốc - Bếp nhà'), findsOneWidget);
    expect(
      tester.getTopLeft(find.byTooltip('Tắt tiếng')).dy,
      lessThan(tester.getTopLeft(find.byTooltip('Thích video')).dy),
    );

    await tester.tap(find.byTooltip('Theo dõi tác giả'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Bỏ theo dõi tác giả'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Theo dõi tác giả'), findsOneWidget);

    await tester.tap(find.byTooltip('Thích video'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.favorite), findsOneWidget);

    await tester.tap(find.byTooltip('Bình luận'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có bình luận.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Món này ngon!');
    await tester.tap(find.byTooltip('Gửi bình luận'));
    await tester.pumpAndSettle();
    expect(find.text('Món này ngon!'), findsOneWidget);
    expect(
      requests,
      containsAllInOrder([
        'GET /api/reels',
        'POST /api/users/9/follow',
        'DELETE /api/users/9/follow',
        'POST /api/reels/2/like',
        'GET /api/reels/2/comments',
        'POST /api/reels/2/comments',
        'GET /api/reels/2/comments',
      ]),
    );
  });

  test('Uploads a caption and video in the FastAPI multipart fields', () async {
    http.Request? sent;
    final api = Api(
      client: MockClient((request) async {
        sent = request;
        return success({'db_id': 3});
      }),
    );
    addTearDown(api.close);

    final response = await api.upload(
      'POST',
      '/reels/upload',
      fields: {'caption': 'Canh chua'},
      files: {
        'video': [
          XFile.fromData(
            Uint8List.fromList(utf8.encode('clip-bytes')),
            path: 'reel.mp4',
            name: 'reel.mp4',
          ),
        ],
      },
    );

    final request = sent!;
    expect(request.url.path, '/api/reels/upload');
    expect(request.method, 'POST');
    expect(request.headers['content-type'], startsWith('multipart/form-data;'));
    final body = utf8.decode(request.bodyBytes);
    expect(body, contains('name="caption"'));
    expect(body, contains('Canh chua'));
    expect(body, contains('name="video"; filename="reel.mp4"'));
    expect(body, contains('clip-bytes'));
    expect(response, {'db_id': 3});
  });
}
