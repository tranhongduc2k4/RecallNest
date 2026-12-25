import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'api.dart';
import 'comments.dart';
import 'library.dart';
import 'ui.dart';

Future<bool?> openRecipe(BuildContext context, Api api, Json recipe) =>
    open<bool>(context, RecipePage(api: api, id: recipe['id']));

Future<void> openRecipeComments(BuildContext context, Api api, Object id) =>
    open<void>(
      context,
      CommentsPage(
        api: api,
        path: '/recipes/$id/comments',
        load: () async =>
            rows(object(await api.get('/recipes/$id'))['comments']),
      ),
    );

String recipeLine(Object? value) {
  if (value is! Json) return label(value);
  return [
    label(value['name'] ?? value['text'] ?? value['description']),
    label(value['quantity'] ?? value['amount']),
    label(value['unit']),
  ].where((part) => part.isNotEmpty).join(' · ');
}

class RecipePage extends StatefulWidget {
  const RecipePage({super.key, required this.api, required this.id});
  final Api api;
  final Object? id;

  @override
  State<RecipePage> createState() => _RecipePageState();
}

class _RecipePageState extends State<RecipePage> {
  Api get api => widget.api;
  String get path => '/recipes/${widget.id}';
  late Future<Json> recipe = fetch();
  bool busy = false;
  final checkedIngredients = <int>{};
  final checkedSteps = <int>{};

  Future<Json> fetch() => api.get(path).then(object);
  void refresh() => setState(() {
    recipe = fetch();
  });

  Future<void> change(Future<Object?> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    final success = await perform(context, action);
    if (!mounted) return;
    setState(() {
      busy = false;
      if (success) recipe = fetch();
    });
  }

  Future<void> rate() async {
    var score = 0;
    var comment = '';
    final rating = await showDialog<Json>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Đánh giá công thức'),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Wrap(
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      tooltip: '$i sao',
                      icon: Icon(
                        i <= score ? Icons.star : Icons.star_outline,
                        color: Colors.amber,
                      ),
                      onPressed: () => update(() => score = i),
                    ),
                ],
              ),
              TextField(
                onChanged: (value) => comment = value.trim(),
                decoration: const InputDecoration(
                  labelText: 'Nhận xét (không bắt buộc)',
                ),
                maxLines: 3,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: score == 0
                  ? null
                  : () => Navigator.pop(context, {
                      'score': score,
                      if (comment.isNotEmpty) 'comment': comment,
                    }),
              child: const Text('Gửi đánh giá'),
            ),
          ],
        ),
      ),
    );
    if (rating != null && mounted) {
      await change(() => api.call('POST', '$path/rate', body: rating));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Chi tiết công thức')),
    body: Load(
      future: recipe,
      retry: refresh,
      builder: (data) {
        final author = object(data['author']);
        final following = author['is_following'] == true;
        final favorite = data['is_favorited'] == true;
        final ingredients = items(data['ingredients']);
        final steps = items(data['instructions']);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
          children: [
            if (imageOf(data).isNotEmpty)
              ClipRRect(
                borderRadius: BorderRadius.circular(22),
                child: AspectRatio(
                  aspectRatio: 1.58,
                  child: media(imageOf(data)),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              titleOf(data),
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (label(data['description']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  label(data['description']),
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(height: 1.5),
                ),
              ),
            if (author.isNotEmpty)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: avatar(author),
                title: Text(nameOf(author)),
                subtitle: Text(label(author['handle'])),
                onTap: () =>
                    open(context, ProfilePage(api: api, userId: author['id'])),
                trailing: author['is_self'] == true
                    ? IconButton(
                        tooltip: 'Chỉnh sửa công thức',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () async {
                          if (await open<bool>(
                                    context,
                                    RecipeEditor(api: api, recipe: data),
                                  ) ==
                                  true &&
                              mounted) {
                            refresh();
                            checkedIngredients.clear();
                            checkedSteps.clear();
                          }
                        },
                      )
                    : author['is_self'] == false && author['id'] != null
                    ? TextButton(
                        onPressed: busy
                            ? null
                            : () => change(
                                () => api.call(
                                  following ? 'DELETE' : 'POST',
                                  '/users/${author['id']}/follow',
                                ),
                              ),
                        child: Text(following ? 'Đang theo dõi' : 'Theo dõi'),
                      )
                    : null,
              ),
            Wrap(
              spacing: 8,
              children: [
                if (data['cook_time_minutes'] != null)
                  Chip(label: Text('${data['cook_time_minutes']} phút')),
                if (data['servings'] != null)
                  Chip(label: Text('${data['servings']} khẩu phần')),
                if (data['difficulty'] != null)
                  Chip(label: Text(label(data['difficulty']))),
                for (final tag in items(data['tags']))
                  Chip(label: Text('#$tag')),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: busy
                      ? null
                      : () => change(
                          () => api.call(
                            favorite ? 'DELETE' : 'POST',
                            '$path/favorite',
                          ),
                        ),
                  icon: Icon(favorite ? Icons.favorite : Icons.favorite_border),
                  label: Text(label(data['favorites_count'], '0')),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : rate,
                  icon: const Icon(Icons.star_outline),
                  label: Text(label(data['ratings_avg'], '0')),
                ),
                FilledButton.tonalIcon(
                  onPressed: () async {
                    await open(
                      context,
                      SaveToCollectionPage(api: api, recipeId: widget.id),
                    );
                    if (mounted) refresh();
                  },
                  icon: Icon(
                    data['is_in_collection'] == true
                        ? Icons.bookmark
                        : Icons.bookmark_add_outlined,
                  ),
                  label: const Text('Lưu'),
                ),
                Builder(
                  builder: (context) => IconButton(
                    tooltip: 'Chia sẻ công thức',
                    onPressed: () => shareText(
                      context,
                      [
                        titleOf(data),
                        ?shareLink('recipe', widget.id),
                      ].join('\n'),
                    ),
                    icon: const Icon(Icons.share_outlined),
                  ),
                ),
              ],
            ),
            const _Heading('Nguyên liệu cần chuẩn bị'),
            if (ingredients.isNotEmpty)
              Card(
                margin: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final (index, ingredient) in ingredients.indexed) ...[
                      if (index > 0)
                        const Divider(height: 1, indent: 16, endIndent: 16),
                      CheckboxListTile(
                        dense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                        ),
                        title: Text(recipeLine(ingredient)),
                        controlAffinity: ListTileControlAffinity.leading,
                        value: checkedIngredients.contains(index),
                        onChanged: (checked) => setState(() {
                          if (checked == true) {
                            checkedIngredients.add(index);
                          } else {
                            checkedIngredients.remove(index);
                          }
                        }),
                      ),
                    ],
                  ],
                ),
              ),
            const _Heading('Các bước nấu'),
            for (final (index, step) in steps.indexed)
              Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: CheckboxListTile(
                  contentPadding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
                  secondary: CircleAvatar(
                    radius: 16,
                    backgroundColor: sage,
                    foregroundColor: green,
                    child: Text('${index + 1}'),
                  ),
                  title: Text(recipeLine(step)),
                  value: checkedSteps.contains(index),
                  onChanged: (checked) => setState(() {
                    if (checked == true) {
                      checkedSteps.add(index);
                    } else {
                      checkedSteps.remove(index);
                    }
                  }),
                ),
              ),
            const _Heading('Bình luận'),
            TextButton.icon(
              onPressed: () async {
                final id = widget.id;
                if (id == null) return;
                await openRecipeComments(context, api, id);
                if (mounted) refresh();
              },
              icon: const Icon(Icons.chat_bubble_outline),
              label: Text(
                'Xem bình luận (${label(data['comments_count'], '0')})',
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontFamily: 'serif', fontWeight: FontWeight.w700),
    ),
  );
}

class RecipeEditor extends StatefulWidget {
  const RecipeEditor({
    super.key,
    required this.api,
    this.recipe,
    this.imagePicker,
  });
  final Api api;
  final Json? recipe;
  final ImagePicker? imagePicker;

  @override
  State<RecipeEditor> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends State<RecipeEditor> {
  final form = GlobalKey<FormState>();
  late final fields = {
    'recipe_name': TextEditingController(
      text: widget.recipe == null ? '' : titleOf(widget.recipe!),
    ),
    for (final key in [
      'description',
      'cook_time_minutes',
      'servings',
      'difficulty',
      'category_name',
    ])
      key: TextEditingController(text: label(widget.recipe?[key])),
    for (final key in ['ingredients', 'instructions'])
      key: TextEditingController(
        text: items(widget.recipe?[key]).map(recipeLine).join('\n'),
      ),
    'tags': TextEditingController(
      text: items(widget.recipe?['tags']).join(', '),
    ),
  };
  late final categories = widget.api.get('/recipes/categories');
  XFile? image;
  bool busy = false;

  @override
  void dispose() {
    for (final controller in fields.values) {
      controller.dispose();
    }
    super.dispose();
  }

  List<String> split(String key, String delimiter) => fields[key]!.text
      .split(delimiter)
      .map((value) => value.trim())
      .where((value) => value.isNotEmpty)
      .toList();

  Future<void> pick() async {
    try {
      final selected = await (widget.imagePicker ?? ImagePicker()).pickImage(
        source: ImageSource.gallery,
        imageQuality: 85,
      );
      if (selected != null && mounted) setState(() => image = selected);
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    if (image == null && widget.recipe == null) {
      showError(context, const ApiException('Hãy chọn ảnh cho công thức.'));
      return;
    }
    setState(() => busy = true);
    final original = widget.recipe;
    final ingredientText = split('ingredients', '\n');
    final instructions = split('instructions', '\n');
    final success = await perform(
      context,
      () => widget.api.upload(
        original == null ? 'POST' : 'PUT',
        original == null ? '/recipes' : '/recipes/${original['id']}',
        fields: {
          for (final key in [
            'recipe_name',
            'description',
            'cook_time_minutes',
            'servings',
            'difficulty',
            'category_name',
          ])
            if (fields[key]!.text.trim().isNotEmpty)
              key: fields[key]!.text.trim(),
          if (original == null ||
              ingredientText.join('\n') !=
                  items(original['ingredients']).map(recipeLine).join('\n'))
            'ingredients': jsonEncode(ingredientText),
          if (original == null ||
              instructions.join('\n') !=
                  items(original['instructions']).map(recipeLine).join('\n'))
            'instructions': jsonEncode(instructions),
          'tags': jsonEncode(split('tags', ',')),
        },
        files: {
          if (image case final selected?) 'image': [selected],
        },
      ),
    );
    if (!mounted) return;
    if (success) {
      Navigator.pop(context, true);
    } else {
      setState(() => busy = false);
    }
  }

  Widget input(
    String key,
    String title, {
    bool required = false,
    bool numeric = false,
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: fields[key],
      maxLines: lines,
      keyboardType: numeric ? TextInputType.number : null,
      decoration: InputDecoration(labelText: title),
      validator: (value) {
        final trimmed = value?.trim() ?? '';
        if (required && trimmed.isEmpty) return 'Vui lòng nhập thông tin này.';
        if (numeric &&
            trimmed.isNotEmpty &&
            (int.tryParse(trimmed) ?? 0) <= 0) {
          return 'Nhập số nguyên dương.';
        }
        return null;
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.recipe == null ? 'Đăng công thức' : 'Chỉnh sửa công thức',
      ),
    ),
    body: Form(
      key: form,
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            OutlinedButton.icon(
              onPressed: busy ? null : pick,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(image?.name ?? 'Chọn ảnh công thức'),
            ),
            const SizedBox(height: 12),
            input('recipe_name', 'Tên món', required: true),
            input('description', 'Mô tả', lines: 3),
            input(
              'ingredients',
              'Nguyên liệu (mỗi dòng một mục)',
              required: true,
              lines: 4,
            ),
            input(
              'instructions',
              'Cách làm (mỗi dòng một bước)',
              required: true,
              lines: 5,
            ),
            input('cook_time_minutes', 'Thời gian nấu (phút)', numeric: true),
            input('servings', 'Khẩu phần', numeric: true),
            input('difficulty', 'Độ khó'),
            FutureBuilder(
              future: categories,
              builder: (context, snapshot) {
                final names = rows(snapshot.data)
                    .map((category) => label(category['name']))
                    .toSet();
                if (names.isEmpty) return input('category_name', 'Danh mục');
                final current = fields['category_name']!.text;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: DropdownButtonFormField<String>(
                    initialValue: names.contains(current) ? current : null,
                    decoration: const InputDecoration(labelText: 'Danh mục'),
                    items: [
                      for (final name in names)
                        DropdownMenuItem(value: name, child: Text(name)),
                    ],
                    onChanged: (name) =>
                        fields['category_name']!.text = name ?? '',
                  ),
                );
              },
            ),
            input('tags', 'Thẻ (phân cách bằng dấu phẩy)'),
            FilledButton(
              onPressed: busy ? null : submit,
              child: Text(busy ? 'Đang lưu…' : 'Lưu công thức'),
            ),
          ],
        ),
      ),
    ),
  );
}

class RecipeCatalogPage extends StatefulWidget {
  const RecipeCatalogPage({super.key, required this.api});

  final Api api;

  @override
  State<RecipeCatalogPage> createState() => _RecipeCatalogPageState();
}

class _RecipeCatalogPageState extends State<RecipeCatalogPage> {
  int page = 1;
  late Future<Json> data = fetch(1);

  Future<Json> fetch(int page) =>
      widget.api.get('/recipes', query: {'page': '$page'}).then(object);

  void loadPage(int next) => setState(() {
    page = next;
    data = fetch(next);
  });

  Future<void> create() async {
    final saved = await open<bool>(context, RecipeEditor(api: widget.api));
    if (mounted && saved == true) loadPage(1);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Công thức'),
      actions: [
        IconButton(
          tooltip: 'Đăng công thức',
          onPressed: create,
          icon: const Icon(Icons.add),
        ),
      ],
    ),
    body: Load(
      future: data,
      retry: () => loadPage(page),
      builder: (result) {
        final totalPages = object(result['pagination'])['total_pages'];
        return Column(
          children: [
            Expanded(
              child: RecipeGrid(
                recipes: rows(result['items']),
                onOpen: (recipe) => openRecipe(context, widget.api, recipe),
              ),
            ),
            if (totalPages is int && totalPages > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Trang trước',
                    onPressed: page > 1 ? () => loadPage(page - 1) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('$page / $totalPages'),
                  IconButton(
                    tooltip: 'Trang sau',
                    onPressed: page < totalPages
                        ? () => loadPage(page + 1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
          ],
        );
      },
    ),
  );
}

class AiPage extends StatefulWidget {
  const AiPage({super.key, required this.api, this.imagePicker});
  final Api api;
  final ImagePicker? imagePicker;

  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  final input = TextEditingController();
  late final picker = widget.imagePicker ?? ImagePicker();
  final List<XFile> images = [];
  List<Json> recipes = [];
  bool busy = false;
  bool hasResult = false;
  static const maxImages = 5;
  static const maxImageBytes = 10 * 1024 * 1024;
  static const timeout = Duration(minutes: 2);

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> choose({bool camera = false}) async {
    if (busy) return;
    if (images.length >= maxImages) {
      showError(context, const ApiException('Mỗi lần phân tích tối đa 5 ảnh.'));
      return;
    }
    setState(() => busy = true);
    try {
      final List<XFile> selected;
      if (camera) {
        final file = await picker.pickImage(
          source: ImageSource.camera,
          imageQuality: 80,
        );
        selected = [?file];
      } else {
        selected = await picker.pickMultiImage(imageQuality: 80);
      }
      if (!mounted) return;
      if (images.length + selected.length > maxImages) {
        showError(
          context,
          const ApiException('Mỗi lần phân tích tối đa 5 ảnh.'),
        );
        return;
      }
      for (final file in selected) {
        if (await file.length() > maxImageBytes) {
          if (mounted) {
            showError(context, const ApiException('Mỗi ảnh tối đa 10 MB.'));
          }
          return;
        }
      }
      if (mounted) {
        setState(() => images.addAll(selected));
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> run(Future<List<Json>> Function() task) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final found = await task();
      if (mounted) {
        setState(() {
          recipes = found;
          hasResult = true;
        });
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  List<String> get ingredients => input.text
      .split(RegExp(r'[,\n]'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  Future<void> saveRecipe(Json recipe) async {
    if (busy) return;
    setState(() => busy = true);
    final success = await perform(
      context,
      () => widget.api.call('POST', '/recipes/save', body: recipe),
    );
    if (!mounted) return;
    setState(() => busy = false);
    if (success) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã lưu vào Sổ tay.')));
    }
  }

  Future<void> revise(Json recipe) async {
    final message = await prompt(
      context,
      'Bạn muốn đổi món thế nào?',
      action: 'Gửi',
    );
    if (message == null || !mounted) return;
    await run(
      () async => [
        object(
          await widget.api.call(
            'POST',
            '/ai/chat',
            body: {
              'ingredients': rows(recipe['ingredients'])
                  .map((row) => label(row['name']))
                  .toList(),
              'current_recipe': titleOf(recipe),
              'user_message': message,
            },
            timeout: timeout,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Gợi ý món bằng AI')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const _Heading('Bạn có nguyên liệu gì?'),
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: busy ? null : () => choose(camera: true),
              icon: const Icon(Icons.camera_alt_outlined),
              label: const Text('Chụp ảnh'),
            ),
            OutlinedButton.icon(
              onPressed: busy ? null : choose,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Chọn ảnh'),
            ),
          ],
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final file in images)
              InputChip(
                label: Text(file.name),
                onDeleted: busy
                    ? null
                    : () => setState(() => images.remove(file)),
              ),
          ],
        ),
        if (images.isNotEmpty)
          FilledButton(
            onPressed: busy
                ? null
                : () => run(
                    () async => [
                      object(
                        await widget.api.upload(
                          'POST',
                          '/ai/analyze',
                          files: {'image_files': List.of(images)},
                        ),
                      ),
                    ],
                  ),
            child: const Text('Phân tích ảnh'),
          ),
        const SizedBox(height: 16),
        TextField(
          controller: input,
          minLines: 1,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Nguyên liệu, phân cách bằng dấu phẩy hoặc xuống dòng',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.tonal(
          onPressed: busy
              ? null
              : () {
                  final values = ingredients;
                  if (values.isEmpty) {
                    showError(
                      context,
                      const ApiException('Hãy nhập ít nhất một nguyên liệu.'),
                    );
                    return;
                  }
                  run(
                    () async => rows(
                      object(
                        await widget.api.call(
                          'POST',
                          '/ai/search',
                          body: {'ingredients': values},
                          timeout: timeout,
                        ),
                      )['recipes'],
                    ),
                  );
                },
          child: const Text('Tìm món từ nguyên liệu'),
        ),
        if (busy) const LinearProgressIndicator(),
        if (hasResult && !busy && recipes.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Chưa có món phù hợp với nguyên liệu đã nhập.'),
          ),
        for (final recipe in recipes) ...[
          _Heading(titleOf(recipe)),
          if (imageOf(recipe).isNotEmpty)
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(height: 180, child: media(imageOf(recipe))),
            ),
          Text(
            rows(recipe['ingredients'])
                .map((item) => label(item['name']))
                .join(', '),
          ),
          for (final (index, step) in items(recipe['instructions']).indexed)
            ListTile(leading: Text('${index + 1}'), title: Text(label(step))),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton(
                onPressed: busy ? null : () => revise(recipe),
                child: const Text('Đổi món'),
              ),
              FilledButton(
                onPressed: busy ? null : () => saveRecipe(recipe),
                child: const Text('Lưu vào Sổ tay'),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}
