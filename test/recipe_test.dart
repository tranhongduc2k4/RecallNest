import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:image_picker/image_picker.dart';
import 'package:recall_nest/api.dart';
import 'package:recall_nest/recipes.dart';

http.Response success(Object data) => http.Response.bytes(
  utf8.encode(jsonEncode({'status': 'success', 'data': data})),
  200,
);

class TestImagePicker extends Fake implements ImagePicker {
  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async => XFile.fromData(
    Uint8List.fromList([1, 2, 3]),
    path: 'recipe.jpg',
    name: 'recipe.jpg',
  );
}

void main() {
  testWidgets('Shows recipe details, submits a rating and posts a comment', (
    tester,
  ) async {
    final recipe = <String, dynamic>{
      'id': 7,
      'recipe_name': 'Canh bí',
      'ingredients': ['Bí đỏ'],
      'instructions': ['Nấu chín bí'],
      'author': {'id': 9, 'name': 'Bếp nhà'},
      'ratings_avg': 0,
      'comments_count': 0,
      'comments': <Json>[],
    };
    final requests = <http.Request>[];
    final api = Api(
      client: MockClient((request) async {
        requests.add(request);
        switch ((request.method, request.url.path)) {
          case ('GET', '/api/recipes/7'):
            return success(recipe);
          case ('GET', '/api/auth/me'):
            return success({'id': 10, 'username': 'test'});
          case ('POST', '/api/recipes/7/rate'):
            recipe['ratings_avg'] = (jsonDecode(request.body) as Json)['score'];
            return success({});
          case ('POST', '/api/recipes/7/comments'):
            final comment = {
              'id': 1,
              'content': (jsonDecode(request.body) as Json)['content'],
              'user': {'id': 10, 'name': 'Người đọc'},
            };
            (recipe['comments'] as List<Json>).add(comment);
            return success(comment);
        }
        return http.Response('{"detail":"Unexpected test request"}', 404);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(MaterialApp(home: RecipePage(api: api, id: 7)));
    await tester.pumpAndSettle();
    expect(find.text('Canh bí'), findsOneWidget);
    expect(find.text('Bí đỏ'), findsOneWidget);
    expect(find.text('Nấu chín bí'), findsOneWidget);
    final ingredient = find.widgetWithText(CheckboxListTile, 'Bí đỏ');
    await tester.ensureVisible(ingredient);
    await tester.tap(ingredient);
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(ingredient).value, isTrue);

    await tester.ensureVisible(find.byIcon(Icons.star_outline));
    await tester.tap(find.byIcon(Icons.star_outline));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('5 sao'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Dễ làm');
    await tester.tap(find.text('Gửi đánh giá'));
    await tester.pumpAndSettle();
    final rating = requests.singleWhere(
      (request) => request.url.path.endsWith('/rate'),
    );
    expect(jsonDecode(rating.body), {'score': 5, 'comment': 'Dễ làm'});

    final openComments = find.text('Xem bình luận (0)');
    await tester.ensureVisible(openComments);
    await tester.tap(openComments);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Cảm ơn công thức!');
    await tester.tap(find.byTooltip('Gửi bình luận'));
    await tester.pumpAndSettle();
    expect(find.text('Cảm ơn công thức!'), findsOneWidget);
  });

  testWidgets('Validates required fields and posts a recipe with an image', (
    tester,
  ) async {
    http.Request? write;
    final api = Api(
      client: MockClient((request) async {
        if (request.method == 'POST') write = request;
        return success(request.method == 'GET' ? [] : {'recipe_id': 7});
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RecipeEditor(api: api, imagePicker: TestImagePicker()),
      ),
    );
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    final save = find.text('Lưu công thức');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('Vui lòng nhập thông tin này.'), findsNWidgets(3));
    expect(write, isNull);

    await tester.ensureVisible(fields.at(0));
    await tester.enterText(fields.at(0), 'Canh bi');
    await tester.enterText(fields.at(2), 'Bi do');
    await tester.enterText(fields.at(3), 'Nau chin bi');
    final choose = find.text('Chọn ảnh công thức');
    await tester.ensureVisible(choose);
    await tester.tap(choose);
    await tester.pumpAndSettle();
    expect(find.text('recipe.jpg'), findsOneWidget);

    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(write?.url.path, '/api/recipes');
    final body = utf8.decode(write!.bodyBytes);
    expect(body, contains('name="recipe_name"'));
    expect(body, contains('Canh bi'));
    expect(body, contains('["Bi do"]'));
    expect(body, contains('["Nau chin bi"]'));
    expect(body, contains('name="image"; filename="recipe.jpg"'));
  });

  testWidgets('Edits a recipe without reuploading its existing image', (
    tester,
  ) async {
    http.Request? write;
    final api = Api(
      client: MockClient((request) async {
        if (request.method == 'PUT') write = request;
        return success([]);
      }),
    );
    addTearDown(api.close);

    await tester.pumpWidget(
      MaterialApp(
        home: RecipeEditor(
          api: api,
          recipe: {
            'id': 7,
            'title': 'Canh bí',
            'ingredients': [
              {'name': 'Bí đỏ', 'quantity': '250', 'unit': 'g'},
            ],
            'instructions': ['Nấu chín bí'],
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, 'Canh bi do');
    final save = find.text('Lưu công thức');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(write?.url.path, '/api/recipes/7');
    final body = utf8.decode(write!.bodyBytes);
    expect(body, contains('Canh bi do'));
    expect(body, isNot(contains('name="image"')));
    expect(body, isNot(contains('name="ingredients"')));
  });
}
