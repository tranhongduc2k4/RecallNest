import 'package:flutter/material.dart';

import 'api.dart';
import 'ui.dart';

class CommentsPage extends StatefulWidget {
  const CommentsPage({
    super.key,
    required this.api,
    required this.path,
    required this.load,
  });

  final Api api;
  final String path;
  final Future<List<Json>> Function() load;

  @override
  State<CommentsPage> createState() => _CommentsPageState();
}

class _CommentsPageState extends State<CommentsPage> {
  final draft = TextEditingController();
  late Future<List<Json>> data = widget.load();
  Json? replying;
  bool busy = false;

  @override
  void dispose() {
    draft.dispose();
    super.dispose();
  }

  void reload() => setState(() {
    data = widget.load();
  });

  Future<bool> change(Future<Object?> Function() task) async {
    if (busy) return false;
    setState(() => busy = true);
    final done = await perform(context, task);
    if (mounted) {
      setState(() {
        busy = false;
        if (done) data = widget.load();
      });
    }
    return done;
  }

  Future<void> send() async {
    final content = draft.text.trim();
    if (content.isEmpty) return;
    final done = await change(
      () => widget.api.call(
        'POST',
        widget.path,
        body: {
          'content': content,
          if (replying case final target?) 'parent_comment_id': target['id'],
        },
      ),
    );
    if (!mounted || !done) return;
    setState(() {
      draft.clear();
      replying = null;
    });
  }

  List<Widget> buildComments(
    List<Json> entries, {
    int depth = 0,
    required List<Json> flattened,
  }) => [
    for (final comment in entries) ...[
      Padding(
        padding: EdgeInsets.only(left: 12.0 * depth.clamp(0, 4)),
        child: ListTile(
          leading: avatar(object(comment['user']), size: 34),
          title: Text(nameOf(object(comment['user']))),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label(comment['content'])),
              TextButton(
                onPressed: busy
                    ? null
                    : () => setState(() => replying = comment),
                child: const Text('Trả lời'),
              ),
            ],
          ),
          trailing: IconButton(
            tooltip: 'Thích bình luận (${label(comment['likesCount'], '0')})',
            onPressed: busy
                ? null
                : () => change(
                    () => widget.api.call(
                      'POST',
                      '/reels/comments/${comment['id']}/like',
                    ),
                  ),
            icon: Icon(
              comment['isLiked'] == true
                  ? Icons.favorite
                  : Icons.favorite_border,
            ),
          ),
        ),
      ),
      ...buildComments(
        flattened
            .where((entry) => entry['parent_comment_id'] == comment['id'])
            .toList(),
        depth: depth + 1,
        flattened: flattened,
      ),
    ],
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Bình luận'),
      actions: [
        IconButton(
          tooltip: 'Làm mới',
          onPressed: reload,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: Column(
      children: [
        Expanded(
          child: Load(
            future: data,
            retry: reload,
            builder: (entries) {
              if (entries.isEmpty) {
                return const EmptyState('Chưa có bình luận.');
              }
              final roots = entries
                  .where((comment) => comment['parent_comment_id'] == null)
                  .toList();
              return ListView(
                children: buildComments(roots, flattened: entries),
              );
            },
          ),
        ),
        if (replying case final target?)
          ListTile(
            title: Text('Trả lời ${nameOf(object(target['user']))}'),
            trailing: IconButton(
              tooltip: 'Hủy trả lời',
              onPressed: () => setState(() => replying = null),
              icon: const Icon(Icons.close),
            ),
          ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: draft,
                    enabled: !busy,
                    onSubmitted: (_) => send(),
                    decoration: const InputDecoration(
                      hintText: 'Viết bình luận',
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Gửi bình luận',
                  onPressed: busy ? null : send,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
