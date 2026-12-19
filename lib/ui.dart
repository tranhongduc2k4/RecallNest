import 'package:flutter/material.dart';

import 'api.dart';

const green = Color(0xff15845b);
const ink = Color(0xff142a21);
const canvas = Color(0xfff7f9f6);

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
