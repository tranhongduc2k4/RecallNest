import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:recall_nest/api.dart';
import 'package:recall_nest/recipes.dart';

http.Response jsonResponse(Object data, [int status = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(data)), status);

Json suggestion(String title) => {
  'recipeName': title,
  'ingredients': [
    {'name': 'Bí đỏ', 'probability': 100},
  ],
  'instructions': ['Nấu chín bí'],
};

XFile image(String name) =>
    XFile.fromData(Uint8List.fromList([1, 2, 3]), path: name, name: name);

class TestAiImagePicker extends Fake implements ImagePicker {
  TestAiImagePicker({this.gallery = const ['bi.jpg', 'rau.jpg']});

  final List<String> gallery;
  final sources = <ImageSource>[];

  @override
  Future<List<XFile>> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    int? limit,
    bool requestFullMetadata = true,
  }) async => gallery.map(image).toList();

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    sources.add(source);
    return image('cam.jpg');
  }
}

void main() {
  testWidgets('Searches by ingredients, revises a suggestion and saves it', (
    tester,
  ) async {
    final requests = <String, Json>{};
    final updated = suggestion('Bí đỏ hấp');
    final api = Api(
      client: MockClient((request) async {
        requests[request.url.path] = jsonDecode(request.body) as Json;
        return switch (request.url.path) {
          '/api/ai/search' => jsonResponse({
            'recipes': [suggestion('Canh bí')],
          }),
          '/api/ai/chat' => jsonResponse(updated),
          '/api/recipes/save' => jsonResponse({
            'status': 'success',
            'data': {'recipe_id': 7},
          }),
          _ => jsonResponse({'detail': 'Unexpected test request'}, 404),
        };
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(MaterialApp(home: AiPage(api: api)));
    final search = find.text('Tìm món từ nguyên liệu');
    await tester.tap(search);
    await tester.pumpAndSettle();
    expect(find.text('Hãy nhập ít nhất một nguyên liệu.'), findsOneWidget);
    expect(requests, isEmpty);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), ' Bí đỏ, trứng\n hành lá, ');
    await tester.tap(search);
    await tester.pumpAndSettle();
    expect(requests['/api/ai/search'], {
      'ingredients': ['Bí đỏ', 'trứng', 'hành lá'],
    });
    expect(find.text('Canh bí'), findsOneWidget);

    final revise = find.text('Đổi món');
    await tester.ensureVisible(revise);
    await tester.tap(revise);
    await tester.pumpAndSettle();
    final prompt = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(prompt, 'Không dùng dầu');
    await tester.tap(find.widgetWithText(FilledButton, 'Gửi'));
    await tester.pumpAndSettle();
    expect(requests['/api/ai/chat'], {
      'ingredients': ['Bí đỏ'],
      'current_recipe': 'Canh bí',
      'user_message': 'Không dùng dầu',
    });
    expect(find.text('Bí đỏ hấp'), findsOneWidget);

    final save = find.text('Lưu vào Sổ tay');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(requests['/api/recipes/save'], updated);
    expect(find.text('Đã lưu vào Sổ tay.'), findsOneWidget);
  });

  testWidgets('Sends camera and gallery images as repeated multipart fields', (
    tester,
  ) async {
    http.Request? analysis;
    final picker = TestAiImagePicker();
    final api = Api(
      client: MockClient((request) async {
        analysis = request;
        return jsonResponse(suggestion('Canh bí từ ảnh'));
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: AiPage(api: api, imagePicker: picker),
      ),
    );
    await tester.tap(find.text('Chọn ảnh'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Chụp ảnh'));
    await tester.pumpAndSettle();
    expect(picker.sources, [ImageSource.camera]);
    expect(find.byType(InputChip), findsNWidgets(3));

    await tester.tap(find.text('Phân tích ảnh'));
    await tester.pumpAndSettle();
    final request = analysis!;
    expect(request.method, 'POST');
    expect(request.url.path, '/api/ai/analyze');
    expect(request.headers['content-type'], startsWith('multipart/form-data;'));
    final body = utf8.decode(request.bodyBytes);
    expect(RegExp('name="image_files"').allMatches(body), hasLength(3));
    for (final name in ['bi.jpg', 'rau.jpg', 'cam.jpg']) {
      expect(body, contains('filename="$name"'));
    }
    expect(find.text('Canh bí từ ảnh'), findsOneWidget);
  });

  testWidgets('Rejects a selection with more than five photos', (tester) async {
    final api = Api(client: MockClient((_) async => jsonResponse({}, 500)));
    addTearDown(api.close);
    final picker = TestAiImagePicker(
      gallery: List.generate(6, (index) => 'image-$index.jpg'),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AiPage(api: api, imagePicker: picker),
      ),
    );
    await tester.tap(find.text('Chọn ảnh'));
    await tester.pumpAndSettle();
    expect(find.text('Mỗi lần phân tích tối đa 5 ảnh.'), findsOneWidget);
    expect(find.text('Phân tích ảnh'), findsNothing);
  });
}
