import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import 'api.dart';

const green = Color(0xff15845b);
const ink = Color(0xff142a21);
const canvas = Color(0xfff7f9f6);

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
