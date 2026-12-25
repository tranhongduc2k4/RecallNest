import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';

const green = Color(0xff28a745);
const greenDark = Color(0xff1e7e34);
const ink = Color(0xff1a3a1a);
const muted = Color(0xff64748b);
const canvas = Color(0xffffffff);
const linen = Color(0xffffffff);
const surfaceMuted = Color(0xfff2f3f5);
const sage = Color(0xffe8f5e9);
const hairline = Color(0xffe8f0e8);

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
    this.badge = '',
    this.subtitle = '',
  });

  final String title;
  final String action;
  final IconData icon;
  final VoidCallback? onTap;
  final String image;
  final String badge;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      boxShadow: const [
        BoxShadow(
          color: Color(0x2628a745),
          blurRadius: 12,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Material(
      color: const Color(0xff143219),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (image.isNotEmpty)
            Positioned.fill(child: ExcludeSemantics(child: media(image))),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xc2143219),
                    Color(0x99143219),
                    Color(0x88143219),
                  ],
                ),
              ),
            ),
          ),
          if (image.isEmpty)
            Positioned(
              right: -12,
              top: -8,
              child: Icon(icon, size: 124, color: const Color(0x26ffffff)),
            ),
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 15, 16, 15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (badge.isNotEmpty) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: green,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(icon, size: 13, color: Colors.white),
                          const SizedBox(width: 5),
                          Text(
                            badge,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ] else ...[
                    Icon(icon, size: 22, color: const Color(0xffbbf7d0)),
                    const SizedBox(height: 6),
                  ],
                  Text(
                    title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 19,
                      fontWeight: FontWeight.w900,
                      height: 1.2,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xffe2e8f0),
                        fontSize: 12.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                  const SizedBox(height: 11),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.bolt_rounded, size: 16, color: green),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              action,
                              style: const TextStyle(
                                color: green,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          const Icon(
                            Icons.arrow_forward_rounded,
                            size: 15,
                            color: green,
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
      final badgeText = label(recipe['badge']).trim();
      final authorName = recipe['author'] is Json
          ? nameOf(object(recipe['author']))
          : label(recipe['author']);
      return Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Stack(
          fit: StackFit.expand,
          children: [
            media(url),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Color(0x33000000),
                    Color(0xd1000000),
                  ],
                  stops: [0, 0.45, 1],
                ),
              ),
            ),
            if (badgeText.isNotEmpty)
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xffff7a45), Color(0xffff3d3d)],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.local_fire_department_rounded,
                        size: 12,
                        color: Colors.white,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        badgeText,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            InkWell(
              onTap: onTap,
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titleOf(recipe),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                        ),
                      ),
                      if (authorName.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          'bởi $authorName',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Color(0xe6ffffff),
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ],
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
