import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';

const green = Color(0xff15845b);
const ink = Color(0xff142a21);
const canvas = Color(0xfff7f9f6);

String? shareLink(String kind, Object? id) {
  const configured = String.fromEnvironment('APP_BASE_URL');
  if (id == null || (configured.isEmpty && !kIsWeb)) return null;
  final uri = configured.isEmpty ? Uri.base : Uri.parse(configured);
  return uri.replace(queryParameters: {kind: '$id'}, fragment: '').toString();
}

Future<void> shareText(BuildContext context, String text) async {
  final box = context.findRenderObject();
  final origin = box is RenderBox && box.hasSize
      ? box.localToGlobal(Offset.zero) & box.size
      : null;
  await perform(
    context,
    () => SharePlus.instance.share(
      ShareParams(text: text, sharePositionOrigin: origin),
    ),
  );
}

String titleOf(Json item) => label(
  item['title'] ?? item['recipe_name'] ?? item['recipeName'] ?? item['name'],
  'Công thức',
);

String imageOf(Json item) => label(
  item['image'] ?? item['image_url'] ?? item['imageUrl'] ?? item['cover_image'],
);

String nameOf(Json item) => label(
  item['full_name'] ?? item['name'] ?? item['username'] ?? item['handle'],
  'Đầu bếp',
);

Widget media(String url, {IconData placeholder = Icons.restaurant_menu}) {
  final fallback = ColoredBox(
    color: const Color(0xffe3eee6),
    child: Center(child: Icon(placeholder, size: 38, color: green)),
  );
  if (url.isEmpty) return fallback;
  return Image.network(
    url,
    fit: BoxFit.cover,
    width: double.infinity,
    height: double.infinity,
    errorBuilder: (_, _, _) => fallback,
  );
}

Widget avatar(Json user, {double size = 46}) => ClipOval(
  child: SizedBox.square(
    dimension: size,
    child: media(label(user['avatar']), placeholder: Icons.person_outline),
  ),
);

void showError(BuildContext context, Object error) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        error is ApiException
            ? error.message
            : 'Có lỗi xảy ra. Vui lòng thử lại.',
      ),
    ),
  );
}

Future<bool> perform(
  BuildContext context,
  Future<Object?> Function() action,
) async {
  try {
    await action();
    return true;
  } catch (error) {
    if (context.mounted) showError(context, error);
    return false;
  }
}

Future<T?> open<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

Future<String?> prompt(
  BuildContext context,
  String title, {
  String? initial,
  String hint = '',
  String action = 'Lưu',
  bool allowEmpty = false,
}) => showDialog<String>(
  context: context,
  builder: (_) => _TextPrompt(
    title: title,
    initial: initial,
    hint: hint,
    action: action,
    allowEmpty: allowEmpty,
  ),
);

class _TextPrompt extends StatefulWidget {
  const _TextPrompt({
    required this.title,
    this.initial,
    required this.hint,
    required this.action,
    required this.allowEmpty,
  });

  final String title;
  final String? initial;
  final String hint;
  final String action;
  final bool allowEmpty;

  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  late final _controller = TextEditingController(text: widget.initial);

  void submit() {
    final text = _controller.text.trim();
    if (widget.allowEmpty || text.isNotEmpty) Navigator.pop(context, text);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: _controller,
      autofocus: true,
      decoration: InputDecoration(hintText: widget.hint),
      onSubmitted: (_) => submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Hủy'),
      ),
      FilledButton(onPressed: submit, child: Text(widget.action)),
    ],
  );
}

Future<bool> confirm(BuildContext context, String title) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    ) ??
    false;

class EmptyState extends StatelessWidget {
  const EmptyState(
    this.message, {
    super.key,
    this.retry,
    this.icon = Icons.inbox_outlined,
  });

  final String message;
  final VoidCallback? retry;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: green, size: 40),
          const SizedBox(height: 12),
          Text(message, textAlign: TextAlign.center),
          if (retry != null)
            TextButton(onPressed: retry, child: const Text('Thử lại')),
        ],
      ),
    ),
  );
}

class Load<T> extends StatelessWidget {
  const Load({
    super.key,
    required this.future,
    required this.builder,
    this.retry,
  });

  final Future<T> future;
  final Widget Function(T) builder;
  final VoidCallback? retry;

  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (snapshot.hasError) {
        final error = snapshot.error;
        return EmptyState(
          error is ApiException ? error.message : 'Không thể tải dữ liệu.',
          retry: retry,
          icon: Icons.cloud_off_outlined,
        );
      }
      return builder(snapshot.data as T);
    },
  );
}

class RecipeGrid extends StatelessWidget {
  const RecipeGrid({super.key, required this.recipes, required this.onOpen});

  final List<Json> recipes;
  final ValueChanged<Json> onOpen;

  @override
  Widget build(BuildContext context) {
    if (recipes.isEmpty) return const EmptyState('Chưa có công thức.');
    return LayoutBuilder(
      builder: (context, constraints) => GridView.builder(
        padding: const EdgeInsets.all(16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: constraints.maxWidth >= 680 ? 3 : 2,
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          mainAxisExtent: 210,
        ),
        itemCount: recipes.length,
        itemBuilder: (context, index) {
          final recipe = recipes[index];
          return RecipeCard(recipe: recipe, onTap: () => onOpen(recipe));
        },
      ),
    );
  }
}

class RecipeCard extends StatelessWidget {
  const RecipeCard({super.key, required this.recipe, required this.onTap});

  final Json recipe;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: media(imageOf(recipe))),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              titleOf(recipe),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    ),
  );
}
