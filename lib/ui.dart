import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';

const green = Color(0xff14734e);
const ink = Color(0xff172a22);
const canvas = Color(0xfff8faf6);
const linen = Color(0xffffffff);
const sage = Color(0xffe1f0e4);
const hairline = Color(0xffe2e9df);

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
    webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
    frameBuilder: (_, child, frame, wasSynchronouslyLoaded) =>
        wasSynchronouslyLoaded || frame != null ? child : fallback,
    errorBuilder: (_, _, _) => fallback,
  );
}

class KitchenFeature extends StatelessWidget {
  const KitchenFeature({
    super.key,
    required this.title,
    required this.action,
    required this.icon,
    required this.onTap,
    this.image = '',
  });

  final String title;
  final String action;
  final IconData icon;
  final VoidCallback? onTap;
  final String image;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xff174a38),
    borderRadius: BorderRadius.circular(22),
    clipBehavior: Clip.antiAlias,
    child: Stack(
      children: [
        if (image.isNotEmpty)
          Positioned.fill(child: ExcludeSemantics(child: media(image))),
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xff123b2e),
                  Color(0x99143e30),
                  Color(0x55143e30),
                ],
                stops: [0, .57, 1],
              ),
            ),
          ),
        ),
        if (image.isEmpty)
          Positioned(
            right: -13,
            top: -9,
            child: Icon(icon, size: 130, color: const Color(0x30c5eed3)),
          ),
        InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 17, 24, 17),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(icon, size: 22, color: const Color(0xffc9f4d4)),
                const SizedBox(height: 7),
                Text(
                  title,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1.13,
                  ),
                ),
                const SizedBox(height: 12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: const Color(0xffe2f3df),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            action,
                            style: const TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          size: 17,
                          color: ink,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

Widget avatar(Json user, {double size = 46}) {
  final value = label(user['avatar']);
  final isEmoji =
      value.isNotEmpty && !(Uri.tryParse(value)?.hasScheme ?? false);
  return ClipOval(
    child: SizedBox.square(
      dimension: size,
      child: isEmoji
          ? ColoredBox(
              color: const Color(0xffe3eee6),
              child: Center(
                child: Text(
                  value,
                  maxLines: 1,
                  style: TextStyle(fontSize: size * .48),
                ),
              ),
            )
          : media(value, placeholder: Icons.person_outline),
    ),
  );
}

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
  const RecipeGrid({
    super.key,
    required this.recipes,
    required this.onOpen,
    this.selected,
  });

  final List<Json> recipes;
  final ValueChanged<Json> onOpen;
  final Set<int>? selected;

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
          final card = RecipeCard(recipe: recipe, onTap: () => onOpen(recipe));
          if (selected == null) return card;
          final checked = selected!.contains(int.tryParse(label(recipe['id'])));
          return Semantics(
            selected: checked,
            child: Stack(
              fit: StackFit.expand,
              children: [
                card,
                Positioned(
                  top: 8,
                  right: 8,
                  child: IgnorePointer(
                    child: CircleAvatar(
                      radius: 14,
                      child: Icon(
                        checked ? Icons.check : Icons.circle_outlined,
                        size: 18,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class RecipeCard extends StatelessWidget {
  const RecipeCard({
    super.key,
    required this.recipe,
    required this.onTap,
    this.imageFirst = false,
  });

  final Json recipe;
  final VoidCallback onTap;
  final bool imageFirst;

  @override
  Widget build(BuildContext context) {
    final minutes = label(recipe['cook_time_minutes']);
    final url = imageOf(recipe);
    if (imageFirst && url.isNotEmpty) {
      return Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            media(url),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xd917281f)],
                  stops: [.34, 1],
                ),
              ),
            ),
            InkWell(
              onTap: onTap,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.all(9),
                  child: Text(
                    titleOf(recipe),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  media(imageOf(recipe)),
                  if (minutes.isNotEmpty)
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: linen,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          child: Text(
                            '$minutes phút',
                            style: const TextStyle(
                              color: ink,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Text(
                titleOf(recipe),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
