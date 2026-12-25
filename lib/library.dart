import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'api.dart';
import 'recipes.dart';
import 'reels.dart';
import 'ui.dart';

class NotebookPage extends StatefulWidget {
  const NotebookPage({super.key, required this.api});
  final Api api;

  @override
  State<NotebookPage> createState() => _NotebookPageState();
}

class _NotebookPageState extends State<NotebookPage> {
  static const endpoints = [
    '/recipes/list',
    '/collections/recipes/all',
    '/collections',
  ];
  int section = 0;
  bool selecting = false;
  bool removing = false;
  final selected = <int>{};
  late Future<List<Json>> data = fetch();
  Api get api => widget.api;

  Future<List<Json>> fetch() => api.get(endpoints[section]).then(rows);
  void reload() => setState(() {
    data = fetch();
    data.ignore();
  });

  Future<void> unsave() async {
    if (removing || selected.isEmpty) return;
    final ids = selected.toList();
    if (!await confirm(context, 'Bỏ lưu ${ids.length} công thức?') ||
        !mounted ||
        section != 1) {
      return;
    }
    setState(() => removing = true);
    final success = await perform(
      context,
      () => api.call(
        'POST',
        '/collections/recipes/unsave',
        body: {'recipe_ids': ids},
      ),
    );
    if (!mounted) return;
    setState(() {
      removing = false;
      if (success) {
        selecting = false;
        selected.clear();
        data = fetch()..ignore();
      }
    });
  }

  Future<void> create() async {
    final name = await prompt(
      context,
      'Tạo bộ sưu tập',
      hint: 'Tên bộ sưu tập',
    );
    if (name == null || !mounted) return;
    if (await perform(
          context,
          () => api.call('POST', '/collections', body: {'name': name}),
        ) &&
        mounted) {
      setState(() {
        section = 2;
        selecting = false;
        selected.clear();
        data = fetch()..ignore();
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white,
      toolbarHeight: 62,
      title: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 7,
                height: 7,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: green, shape: BoxShape.circle),
                ),
              ),
              SizedBox(width: 6),
              Text(
                'GÓC BẾP CỦA BẠN',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w800,
                  color: green,
                  letterSpacing: 0.9,
                ),
              ),
            ],
          ),
          SizedBox(height: 2),
          Text(
            'Sổ tay ẩm thực',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Gợi ý món bằng AI',
          onPressed: removing
              ? null
              : () async {
                  await open(context, AiPage(api: api));
                  if (mounted) reload();
                },
          icon: const Icon(Icons.auto_awesome_outlined, color: green),
        ),
        IconButton(
          tooltip: 'Tạo bộ sưu tập',
          onPressed: removing ? null : create,
          icon: const Icon(Icons.create_new_folder_outlined, color: ink),
        ),
      ],
    ),
    body: Column(
      children: [
        if (!selecting)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FutureBuilder(
                future: data,
                builder: (context, snapshot) => KitchenFeature(
                  image:
                      (snapshot.data ?? const <Json>[])
                          .map(imageOf)
                          .where((url) => url.isNotEmpty)
                          .firstOrNull ??
                      '',
                  badge: 'BỘ SƯU TẬP',
                  title: 'Gom công thức theo cách của bạn',
                  action: 'Tạo bộ sưu tập mới',
                  icon: Icons.bookmark_add_outlined,
                  onTap: removing ? null : create,
                ),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<int>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: sage,
                selectedForegroundColor: green,
                side: const BorderSide(color: hairline),
              ),
              segments: const [
                ButtonSegment(value: 0, label: Text('Của tôi')),
                ButtonSegment(value: 1, label: Text('Đã lưu')),
                ButtonSegment(value: 2, label: Text('Bộ sưu tập')),
              ],
              selected: {section},
              onSelectionChanged: removing
                  ? null
                  : (value) => setState(() {
                      section = value.single;
                      selecting = false;
                      selected.clear();
                      data = fetch()..ignore();
                    }),
            ),
          ),
        ),
        Expanded(
          child: Load(
            future: data,
            retry: reload,
            builder: (entries) {
              if (section == 2) {
                if (entries.isEmpty) {
                  return const EmptyState('Bạn chưa có bộ sưu tập.');
                }
                return GridView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 215,
                    mainAxisExtent: 126,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: entries.length,
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    return _NotebookFolder(
                      entry: entry,
                      onTap: () async {
                        await open(
                          context,
                          CollectionPage(api: api, id: entry['id']),
                        );
                        if (mounted) reload();
                      },
                    );
                  },
                );
              }
              if (section == 1) {
                if (entries.isEmpty) {
                  return const EmptyState('Bạn chưa lưu công thức nào.');
                }
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('${entries.length} công thức'),
                          TextButton(
                            onPressed: removing
                                ? null
                                : () => setState(() {
                                    selecting = !selecting;
                                    selected.clear();
                                  }),
                            child: Text(selecting ? 'Hủy chọn' : 'Chọn món'),
                          ),
                        ],
                      ),
                    ),
                    if (selecting)
                      FilledButton.tonalIcon(
                        onPressed: removing || selected.isEmpty ? null : unsave,
                        icon: const Icon(Icons.bookmark_remove_outlined),
                        label: Text('Bỏ lưu (${selected.length})'),
                      ),
                    Expanded(
                      child: RecipeGrid(
                        recipes: entries,
                        selected: selecting ? selected : null,
                        onOpen: (item) async {
                          if (removing) return;
                          if (!selecting) {
                            await openRecipe(context, api, item);
                            if (mounted) reload();
                            return;
                          }
                          final id = int.tryParse(label(item['id']));
                          if (id == null) return;
                          setState(() {
                            if (!selected.add(id)) selected.remove(id);
                          });
                        },
                      ),
                    ),
                  ],
                );
              }
              if (entries.isEmpty) {
                return const EmptyState('Bạn chưa tạo công thức nào.');
              }
              return ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  for (final entry in entries)
                    Card(
                      child: ListTile(
                        title: Text(titleOf(entry)),
                        onTap: () async {
                          await openRecipe(context, api, entry);
                          if (mounted) reload();
                        },
                        trailing: IconButton(
                          tooltip: 'Xóa công thức',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            if (!await confirm(context, 'Xóa công thức này?') ||
                                !context.mounted) {
                              return;
                            }
                            final result = await perform(
                              context,
                              () =>
                                  api.call('DELETE', '/recipes/${entry['id']}'),
                            );
                            if (result && mounted) reload();
                          },
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _NotebookFolder extends StatelessWidget {
  const _NotebookFolder({required this.entry, required this.onTap});
  final Json entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cover = imageOf(entry);
    final photographed = cover.isNotEmpty;
    return Card(
      margin: EdgeInsets.zero,
      color: sage,
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (photographed) ...[
            media(cover),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x66182e25), Color(0xe51b2c22)],
                ),
              ),
            ),
          ],
          InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.folder_outlined,
                    color: photographed ? Colors.white : green,
                  ),
                  const Spacer(),
                  Text(
                    label(entry['name']),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: photographed ? Colors.white : ink,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${label(entry['recipe_count'], '0')} công thức',
                    style: TextStyle(
                      color: photographed ? Colors.white : green,
                      fontSize: 12,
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
}

class CollectionPage extends StatefulWidget {
  const CollectionPage({super.key, required this.api, required this.id});
  final Api api;
  final Object? id;

  @override
  State<CollectionPage> createState() => _CollectionPageState();
}

class _CollectionPageState extends State<CollectionPage> {
  String get path => '/collections/${widget.id}';
  late Future<Json> data = fetch();

  Future<Json> fetch() => widget.api.get(path).then(object);
  void reload() => setState(() {
    data = fetch();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bộ sưu tập')),
    body: Load(
      future: data,
      retry: reload,
      builder: (collection) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            label(collection['name']),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          Wrap(
            spacing: 8,
            children: [
              TextButton(
                onPressed: () async {
                  final name = await prompt(
                    context,
                    'Đổi tên bộ sưu tập',
                    initial: label(collection['name']),
                  );
                  if (name == null || !context.mounted) return;
                  if (await perform(
                        context,
                        () => widget.api.call(
                          'PUT',
                          path,
                          body: {
                            'name': name,
                            if (collection['cover_image'] != null)
                              'cover_image': collection['cover_image'],
                          },
                        ),
                      ) &&
                      mounted) {
                    reload();
                  }
                },
                child: const Text('Đổi tên'),
              ),
              TextButton(
                onPressed: () async {
                  if (!await confirm(context, 'Xóa bộ sưu tập này?') ||
                      !context.mounted) {
                    return;
                  }
                  if (await perform(
                        context,
                        () => widget.api.call('DELETE', path),
                      ) &&
                      context.mounted) {
                    Navigator.pop(context);
                  }
                },
                child: const Text('Xóa bộ sưu tập'),
              ),
            ],
          ),
          if (rows(collection['recipes']).isEmpty)
            const EmptyState('Bộ sưu tập chưa có công thức.'),
          for (final recipe in rows(collection['recipes']))
            ListTile(
              leading: SizedBox.square(
                dimension: 44,
                child: media(imageOf(recipe)),
              ),
              title: Text(titleOf(recipe)),
              onTap: () => openRecipe(context, widget.api, recipe),
              trailing: IconButton(
                tooltip: 'Gỡ khỏi bộ sưu tập',
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () async {
                  if (await perform(
                        context,
                        () => widget.api.call(
                          'DELETE',
                          '$path/recipes/${recipe['id']}',
                        ),
                      ) &&
                      mounted) {
                    reload();
                  }
                },
              ),
            ),
        ],
      ),
    ),
  );
}

class SaveToCollectionPage extends StatefulWidget {
  const SaveToCollectionPage({
    super.key,
    required this.api,
    required this.recipeId,
  });
  final Api api;
  final Object? recipeId;

  @override
  State<SaveToCollectionPage> createState() => _SaveToCollectionPageState();
}

class _SaveToCollectionPageState extends State<SaveToCollectionPage> {
  late Future<List<Object?>> data = fetch();
  bool busy = false;

  Future<List<Object?>> fetch() => Future.wait([
    widget.api.get('/collections'),
    widget.api.get('/collections/by-recipe/${widget.recipeId}'),
  ]);

  Future<void> change(Future<Object?> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    final success = await perform(context, action);
    if (!mounted) return;
    setState(() {
      busy = false;
      if (success) data = fetch();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Lưu vào bộ sưu tập'),
      actions: [
        IconButton(
          tooltip: 'Tạo bộ sưu tập',
          icon: const Icon(Icons.add),
          onPressed: busy
              ? null
              : () async {
                  final name = await prompt(context, 'Tạo bộ sưu tập');
                  if (name != null && mounted) {
                    await change(
                      () => widget.api.call(
                        'POST',
                        '/collections',
                        body: {'name': name},
                      ),
                    );
                  }
                },
        ),
      ],
    ),
    body: Load(
      future: data,
      retry: () => setState(() {
        data = fetch();
      }),
      builder: (result) {
        final collections = rows(result.first);
        final checked = items(object(result.last)['collection_ids']);
        if (collections.isEmpty) {
          return const EmptyState('Tạo bộ sưu tập để lưu công thức.');
        }
        return ListView(
          children: [
            for (final collection in collections)
              CheckboxListTile(
                title: Text(label(collection['name'])),
                value: checked.contains(collection['id']),
                onChanged: busy
                    ? null
                    : (value) => change(
                        () => widget.api.call(
                          value == true ? 'POST' : 'DELETE',
                          '/collections/${collection['id']}/recipes/${widget.recipeId}',
                        ),
                      ),
              ),
          ],
        );
      },
    ),
  );
}

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.api,
    this.userId,
    this.onChanged,
    this.onSignOut,
  });

  final Api api;
  final Object? userId;
  final ValueChanged<Json>? onChanged;
  final Future<void> Function()? onSignOut;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  Api get api => widget.api;
  late Future<Json> data = fetch();
  int reelType = 0;
  bool busy = false;
  bool dark = false;
  Future<List<Json>>? ownCollections;

  Future<List<Json>> fetchCollections() => api.get('/collections').then(rows);

  Future<Json> fetch() async => object(
    await api.get(
      widget.userId == null ? '/auth/me' : '/users/${widget.userId}/profile',
    ),
  );

  Future<void> change(Future<Object?> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    final success = await perform(context, () async {
      await action();
      final refreshed = await fetch();
      if (mounted) {
        widget.onChanged?.call(refreshed);
        setState(() {
          data = Future.value(refreshed);
        });
      }
      return refreshed;
    });
    if (mounted && (success || busy)) setState(() => busy = false);
  }

  Future<void> changeAvatar() async {
    const pickPhoto = 'photo';
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Chọn ảnh đại diện'),
                onTap: () => Navigator.pop(context, pickPhoto),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final emoji in ['👨‍🍳', '👩‍🍳', '🍜', '🍳', '🥗'])
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context, emoji),
                      child: Text(emoji, style: const TextStyle(fontSize: 24)),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice != pickPhoto) {
      await change(
        () => api.call('PUT', '/auth/me/update', body: {'avatar': choice}),
      );
      return;
    }
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        imageQuality: 84,
      );
      if (file != null && mounted) {
        await change(
          () => api.upload(
            'POST',
            '/auth/me/avatar',
            files: {
              'file': [file],
            },
          ),
        );
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: dark
        ? ThemeData(colorSchemeSeed: green, brightness: Brightness.dark)
        : Theme.of(context),
    child: Builder(builder: buildProfile),
  );

  Widget buildProfile(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.userId == null ? 'Tài khoản' : 'Hồ sơ đầu bếp'),
      actions: [
        if (widget.userId == null)
          IconButton(
            tooltip: dark ? 'Dùng nền sáng' : 'Dùng nền tối',
            onPressed: () => setState(() => dark = !dark),
            icon: Icon(
              dark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
          ),
        if (widget.onSignOut case final signOut?)
          IconButton(
            tooltip: 'Đăng xuất',
            onPressed: () => perform(context, () async => signOut()),
            icon: const Icon(Icons.logout),
          ),
      ],
    ),
    body: Load(
      future: data,
      retry: () => setState(() {
        data = fetch();
      }),
      builder: (profile) {
        final own = widget.userId == null || profile['is_self'] == true;
        final id = profile['id'];
        final following = profile['is_following'] == true;
        final reels = rows(profile[reelType == 0 ? 'my_reels' : 'liked_reels']);
        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: dark
                      ? const Color(0xff2c2c2c)
                      : const Color(0xfff1f2f5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  label(profile['status_badge'], 'Tám chuyện nào 💬'),
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: dark ? Colors.white70 : const Color(0xff333333),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(44),
                onTap: !own || busy ? null : changeAvatar,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: dark
                              ? Colors.white24
                              : const Color(0xffeeeeee),
                          width: 1.5,
                        ),
                      ),
                      child: avatar(profile, size: 84),
                    ),
                    if (own)
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: const Color(0xff00b2ff),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: const Icon(
                            Icons.add,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              nameOf(profile),
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '@${label(profile['handle'] ?? profile['username']).replaceFirst(RegExp(r'^@'), '')}',
              textAlign: TextAlign.center,
              style: const TextStyle(color: muted, fontSize: 13.5),
            ),
            if (label(profile['bio']).isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: Text(
                  label(profile['bio']),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, height: 1.4),
                ),
              ),
            const SizedBox(height: 8),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 4,
              children: [
                TextButton(
                  onPressed: id == null
                      ? null
                      : () => open(
                          context,
                          PeoplePage(api: api, id: id, followers: true),
                        ),
                  child: Text(
                    '${label(profile['follower_count'], '0')} người theo dõi',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const Text('|', style: TextStyle(color: Color(0xffdddddd))),
                TextButton(
                  onPressed: id == null
                      ? null
                      : () => open(
                          context,
                          PeoplePage(api: api, id: id, followers: false),
                        ),
                  child: Text(
                    '${label(profile['following_count'], '0')} đang theo dõi',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const Text('|', style: TextStyle(color: Color(0xffdddddd))),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Text(
                    '${label(profile['total_likes_count'], '0')} lượt thích',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (own)
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                children: [
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: dark
                          ? const Color(0xff2c2c2c)
                          : const Color(0xfff1f2f5),
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: busy
                        ? null
                        : () async {
                            final name = await prompt(
                              context,
                              'Tên hiển thị',
                              initial: nameOf(profile),
                            );
                            if (name != null && mounted) {
                              await change(
                                () => api.call(
                                  'PUT',
                                  '/auth/me/update',
                                  body: {'full_name': name},
                                ),
                              );
                            }
                          },
                    child: const Text('Đổi tên'),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: dark
                          ? const Color(0xff2c2c2c)
                          : const Color(0xfff1f2f5),
                      side: BorderSide.none,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    onPressed: busy
                        ? null
                        : () async {
                            final bio = await prompt(
                              context,
                              'Giới thiệu',
                              initial: label(profile['bio']),
                              allowEmpty: true,
                            );
                            if (bio != null && mounted) {
                              await change(
                                () => api.call(
                                  'PUT',
                                  '/auth/me/update',
                                  body: {'bio': bio},
                                ),
                              );
                            }
                          },
                    child: const Text('Sửa giới thiệu'),
                  ),
                  IconButton(
                    tooltip: 'Cài đặt thông báo',
                    onPressed: () =>
                        open(context, NotificationSettingsPage(api: api)),
                    icon: const Icon(Icons.settings_outlined),
                  ),
                ],
              )
            else
              Center(
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: following
                        ? const Color(0xfff1f2f5)
                        : const Color(0xfffe2c55),
                    foregroundColor: following ? ink : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  onPressed: busy
                      ? null
                      : () => change(
                          () => api.call(
                            following ? 'DELETE' : 'POST',
                            '/users/$id/follow',
                          ),
                        ),
                  child: Text(following ? 'Đang theo dõi' : 'Theo dõi'),
                ),
              ),
            if (rows(profile['recent_recipes']).isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('Công thức gần đây'),
              ),
              for (final recipe in rows(profile['recent_recipes']))
                ListTile(
                  leading: SizedBox.square(
                    dimension: 42,
                    child: media(imageOf(recipe)),
                  ),
                  title: Text(titleOf(recipe)),
                  onTap: () => openRecipe(context, api, recipe),
                ),
            ],
            if (id != null && own)
              Align(
                child: OutlinedButton.icon(
                  onPressed: () => shareText(
                    context,
                    [nameOf(profile), ?shareLink('chef', id)].join('\n'),
                  ),
                  icon: const Icon(Icons.share_outlined),
                  label: const Text('Chia sẻ hồ sơ'),
                ),
              ),
            const SizedBox(height: 16),
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Reels')),
                ButtonSegment(value: 1, label: Text('Đã thích')),
                ButtonSegment(value: 2, label: Text('Bộ sưu tập')),
              ],
              selected: {reelType},
              onSelectionChanged: (value) => setState(() {
                reelType = value.single;
                if (own && reelType == 2) {
                  ownCollections = fetchCollections()..ignore();
                }
              }),
            ),
            if (reelType == 2)
              if (own)
                Load<List<Json>>(
                  future: ownCollections ??= fetchCollections(),
                  retry: () => setState(() {
                    ownCollections = fetchCollections()..ignore();
                  }),
                  builder: (entries) => collectionList(entries, editable: true),
                )
              else
                collectionList(rows(profile['collections']), editable: false)
            else if (reels.isEmpty)
              const EmptyState('Chưa có video.'),
            for (final reel in reelType == 2 ? const <Json>[] : reels)
              ListTile(
                leading: SizedBox.square(
                  dimension: 44,
                  child: media(
                    label(reel['posterUrl']),
                    placeholder: Icons.play_arrow,
                  ),
                ),
                title: Text(label(reel['caption'], 'Video')),
                trailing: const Icon(Icons.play_arrow),
                onTap: () {
                  final raw = label(reel['db_id'] ?? reel['id']);
                  final reelId = int.tryParse(raw.replaceFirst('reel-', ''));
                  if (reelId != null) {
                    open(context, ReelsPage(api: api, startsAt: reelId));
                  }
                },
              ),
          ],
        );
      },
    ),
  );

  Widget collectionList(List<Json> entries, {required bool editable}) {
    if (entries.isEmpty) {
      return const EmptyState('Chưa có bộ sưu tập nào.');
    }
    return Column(
      children: [
        for (final entry in entries)
          ListTile(
            leading: SizedBox.square(
              dimension: 42,
              child: media(imageOf(entry), placeholder: Icons.folder_outlined),
            ),
            title: Text(titleOf(entry)),
            subtitle: Text(
              '${label(entry['recipe_count'] ?? entry['count'], '0')} công thức',
            ),
            onTap: !editable || entry['id'] == null
                ? null
                : () async {
                    await open(
                      context,
                      CollectionPage(api: api, id: entry['id']),
                    );
                    if (mounted) {
                      setState(() {
                        ownCollections = fetchCollections()..ignore();
                      });
                    }
                  },
          ),
      ],
    );
  }
}

class PeoplePage extends StatefulWidget {
  const PeoplePage({
    super.key,
    required this.api,
    required this.id,
    required this.followers,
  });
  final Api api;
  final Object id;
  final bool followers;

  @override
  State<PeoplePage> createState() => _PeoplePageState();
}

class _PeoplePageState extends State<PeoplePage> {
  int page = 1;
  late Future<Json> people = fetch();

  Future<Json> fetch() => widget.api
      .get(
        '/users/${widget.id}/${widget.followers ? 'followers' : 'following'}',
        query: {'page': '$page'},
      )
      .then(object);

  void go(int next) => setState(() {
    page = next;
    people = fetch();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.followers ? 'Người theo dõi' : 'Đang theo dõi'),
    ),
    body: Load(
      future: people,
      retry: () => go(page),
      builder: (data) {
        final entries = rows(data['items']);
        final pages =
            int.tryParse(label(object(data['pagination'])['total_pages'])) ?? 1;
        if (entries.isEmpty) return const EmptyState('Chưa có người dùng.');
        return ListView(
          children: [
            for (final user in entries)
              ListTile(
                leading: avatar(user),
                title: Text(nameOf(user)),
                subtitle: Text(label(user['handle'])),
                onTap: () => open(
                  context,
                  ProfilePage(api: widget.api, userId: user['id']),
                ),
              ),
            if (pages > 1)
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: 'Trang trước',
                    onPressed: page > 1 ? () => go(page - 1) : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('$page / $pages'),
                  IconButton(
                    tooltip: 'Trang sau',
                    onPressed: page < pages ? () => go(page + 1) : null,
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

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key, required this.api, required this.userId});
  final Api api;
  final Object? userId;

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  late Future<List<Json>> notifications = fetch();
  WebSocketChannel? socket;
  StreamSubscription<Object?>? subscription;
  bool openingNotification = false;
  Api get api => widget.api;

  Future<List<Json>> fetch() =>
      api.get('/notifications', query: {'limit': '100'}).then(rows);
  void refresh() => setState(() {
    notifications = fetch();
  });

  @override
  void initState() {
    super.initState();
    if (widget.userId case final userId?) {
      socket = api.subscribeToNotifications(userId);
      subscription = socket?.stream.listen((_) {
        if (mounted) refresh();
      }, onError: (Object _) {});
    }
  }

  @override
  void dispose() {
    subscription?.cancel();
    socket?.sink.close();
    super.dispose();
  }

  Future<void> mark(Json item, bool read) => api
      .call(
        'PUT',
        '/notifications/${item['id']}/read',
        query: {'is_read': '$read'},
      )
      .then((_) {
        if (mounted) refresh();
      });

  Future<void> visit(Json item) async {
    if (openingNotification) return;
    openingNotification = true;
    try {
      if (item['is_read'] != true) {
        await perform(context, () => mark(item, true));
      }
      if (!mounted) return;
      final id = item['reference_id'];
      if (id == null) return;
      final reference = item['reference_type'];
      final showComments = item['type'] == 'COMMENT';
      if (showComments &&
          (reference == 'recipe' ||
              reference == 'comment' ||
              reference == 'recipe_comment')) {
        await openRecipeComments(context, api, id);
        return;
      }
      final page = switch (reference) {
        'recipe' ||
        'comment' ||
        'recipe_comment' => RecipePage(api: api, id: id),
        'reel' || 'reel_comment' => ReelsPage(
          api: api,
          startsAt: id,
          openComments: showComments,
        ),
        'user' => ProfilePage(api: api, userId: id),
        _ => null,
      };
      if (page != null) await open(context, page);
    } finally {
      openingNotification = false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Thông báo'),
      actions: [
        IconButton(
          tooltip: 'Làm mới',
          onPressed: refresh,
          icon: const Icon(Icons.refresh),
        ),
        IconButton(
          tooltip: 'Cài đặt',
          icon: const Icon(Icons.settings_outlined),
          onPressed: () => open(context, NotificationSettingsPage(api: api)),
        ),
      ],
    ),
    body: Load(
      future: notifications,
      retry: refresh,
      builder: (entries) => entries.isEmpty
          ? const EmptyState('Bạn chưa có thông báo.')
          : ListView(
              children: [
                for (final item in entries)
                  ListTile(
                    leading: avatar(object(item['actor'])),
                    title: Text(label(item['message'])),
                    tileColor: item['is_read'] == true
                        ? null
                        : const Color(0xffe5f3e9),
                    onTap: () => visit(item),
                    trailing: PopupMenuButton<String>(
                      tooltip: 'Tùy chọn thông báo',
                      onSelected: (action) async {
                        final success = await perform(
                          context,
                          () => action == 'delete'
                              ? api.call(
                                  'DELETE',
                                  '/notifications/${item['id']}',
                                )
                              : mark(item, item['is_read'] != true),
                        );
                        if (success && mounted && action == 'delete') refresh();
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'read',
                          child: Text(
                            item['is_read'] == true
                                ? 'Đánh dấu chưa đọc'
                                : 'Đánh dấu đã đọc',
                          ),
                        ),
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Xóa'),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
    ),
  );
}

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key, required this.api});
  final Api api;

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  static const path = '/notifications/settings';
  static const options = {
    'follow_enabled': 'Người theo dõi mới',
    'like_enabled': 'Lượt thích',
    'comment_enabled': 'Bình luận',
    'rating_enabled': 'Đánh giá',
    'new_recipe_enabled': 'Công thức mới',
  };
  late Future<Json> settings = widget.api.get(path).then(object);
  bool busy = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Cài đặt thông báo')),
    body: Load(
      future: settings,
      retry: () => setState(() {
        settings = widget.api.get(path).then(object);
      }),
      builder: (data) => ListView(
        children: [
          for (final option in options.entries)
            SwitchListTile(
              title: Text(option.value),
              value: data[option.key] == true,
              onChanged: busy
                  ? null
                  : (value) async {
                      setState(() => busy = true);
                      final success = await perform(
                        context,
                        () => widget.api.call(
                          'PUT',
                          path,
                          body: {option.key: value},
                        ),
                      );
                      if (mounted) {
                        setState(() {
                          busy = false;
                          if (success) {
                            settings = Future.value({
                              ...data,
                              option.key: value,
                            });
                          }
                        });
                      }
                    },
            ),
        ],
      ),
    ),
  );
}
