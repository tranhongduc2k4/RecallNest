import 'package:flutter/material.dart';

import 'api.dart';
import 'library.dart';
import 'recipes.dart';
import 'ui.dart';

class ExplorePage extends StatefulWidget {
  const ExplorePage({
    super.key,
    required this.api,
    required this.profile,
    required this.openProfile,
  });

  final Api api;
  final Json profile;
  final VoidCallback openProfile;

  @override
  State<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends State<ExplorePage> {
  bool following = false;
  String tag = '';
  int generation = 0;
  late Future<AsyncSnapshot<List<Json>>> chefs = fetchSection(
    '/users/popular-chefs',
  );
  late Future<AsyncSnapshot<List<Json>>> trending = fetchTrending();
  late Future<AsyncSnapshot<List<Json>>> tags = fetchSection('/tags/hot');
  Api get api => widget.api;

  Future<AsyncSnapshot<List<Json>>> fetchTrending() =>
      fetchSection('/recipes/trending', query: {'limit': '8'});

  Future<AsyncSnapshot<List<Json>>> fetchSection(
    String path, {
    Map<String, String>? query,
  }) async {
    try {
      return AsyncSnapshot.withData(
        ConnectionState.done,
        rows(await api.get(path, query: query)),
      );
    } catch (error, stack) {
      return AsyncSnapshot.withError(ConnectionState.done, error, stack);
    }
  }

  Future<void> reload() async {
    setState(() {
      chefs = fetchSection('/users/popular-chefs');
      trending = fetchTrending();
      tags = fetchSection('/tags/hot');
      generation++;
    });
    await Future.wait([chefs, trending, tags]);
  }

  Widget highlight(
    String title,
    Future<AsyncSnapshot<List<Json>>> future,
    VoidCallback retry,
    Widget Function(List<Json>) content,
  ) => FutureBuilder(
    future: future,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const SizedBox.shrink();
      }
      final result = snapshot.requireData;
      if (result.hasError) {
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(title),
          subtitle: const Text('Không thể tải mục này.'),
          trailing: TextButton(onPressed: retry, child: const Text('Thử lại')),
        );
      }
      final data = result.requireData;
      return data.isEmpty
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [SectionHeading(title), content(data)],
            );
    },
  );

  String get greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Chào buổi sáng ☀️';
    if (hour < 18) return 'Chào buổi chiều 🌤️';
    return 'Chào buổi tối 🌙';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: AppBar(
      backgroundColor: Colors.white,
      leadingWidth: 64,
      leading: InkWell(
        onTap: widget.openProfile,
        borderRadius: BorderRadius.circular(28),
        child: Center(child: avatar(widget.profile, size: 44)),
      ),
      titleSpacing: 4,
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            greeting,
            style: const TextStyle(
              color: Color(0xff888888),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          Text(
            nameOf(widget.profile),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xff111111),
              fontWeight: FontWeight.w800,
              fontSize: 17,
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: Color(0xfff5f6f8),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              tooltip: 'Thông báo',
              padding: EdgeInsets.zero,
              onPressed: () => open(
                context,
                NotificationsPage(api: api, userId: widget.profile['id']),
              ),
              icon: const Icon(
                Icons.notifications_none_rounded,
                size: 22,
                color: Color(0xff333333),
              ),
            ),
          ),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton(
      tooltip: 'Đăng công thức',
      backgroundColor: green,
      foregroundColor: Colors.white,
      elevation: 6,
      shape: const CircleBorder(),
      onPressed: () async {
        if (await open<bool>(context, RecipeEditor(api: api)) == true &&
            mounted) {
          reload();
        }
      },
      child: const Icon(Icons.add, size: 30),
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          child: Material(
            color: surfaceMuted,
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: 46,
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => open(context, SearchPage(api: api)),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 14),
                        child: Row(
                          children: [
                            Icon(
                              Icons.search_rounded,
                              size: 20,
                              color: Color(0xff666666),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Tìm món ăn, nguyên liệu hoặc đầu bếp',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: Color(0xff888888),
                                  fontSize: 14,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Tooltip(
                      message: 'Gợi ý món bằng AI',
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => open(context, AiPage(api: api)),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: sage,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.camera_alt_outlined,
                                size: 18,
                                color: green,
                              ),
                              SizedBox(width: 4),
                              Text(
                                'AI Scan',
                                style: TextStyle(
                                  color: green,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Color(0xfff0f0f0), width: 1),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final item in [
                (false, 'Cộng đồng'),
                (true, 'Đang theo dõi'),
              ]) ...[
                InkWell(
                  onTap: () => setState(() => following = item.$1),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: following == item.$1
                              ? green
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                    ),
                    child: Text(
                      item.$2,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.3,
                        color: following == item.$1
                            ? const Color(0xff111111)
                            : const Color(0xffbbbbbb),
                      ),
                    ),
                  ),
                ),
                if (!item.$1) const SizedBox(width: 24),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: following
              ? RecipeFeed(api: api, following: true)
              : RefreshIndicator(
                  color: green,
                  onRefresh: reload,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      FutureBuilder(
                        future: trending,
                        builder: (context, snapshot) {
                          final photos = (snapshot.data?.data ?? const <Json>[])
                              .map(imageOf)
                              .where((url) => url.isNotEmpty);
                          return KitchenFeature(
                            image: photos.firstOrNull ?? '',
                            badge: 'AI GỢI Ý BỮA ĂN HÔM NAY',
                            title: 'Hôm nay nấu gì?',
                            subtitle:
                                'Chạm để AI phân tích & gợi ý món ăn dinh dưỡng cân bằng cho gia đình!',
                            action: 'Khám phá gợi ý AI',
                            icon: Icons.auto_awesome,
                            onTap: () => open(context, AiPage(api: api)),
                          );
                        },
                      ),
                      highlight(
                        'Đầu bếp nổi bật',
                        chefs,
                        () => setState(() {
                          chefs = fetchSection('/users/popular-chefs');
                        }),
                        (data) => SizedBox(
                          height: 88,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: data.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 14),
                            itemBuilder: (context, index) {
                              final chef = data[index];
                              final isFollowed = chef['is_following'] == true;
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => open(
                                  context,
                                  ProfilePage(api: api, userId: chef['id']),
                                ),
                                child: SizedBox(
                                  width: 66,
                                  child: Column(
                                    children: [
                                      Stack(
                                        clipBehavior: Clip.none,
                                        children: [
                                          Container(
                                            width: 60,
                                            height: 60,
                                            padding: const EdgeInsets.all(2),
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: isFollowed
                                                    ? green
                                                    : const Color(0xffe0e0e0),
                                                width: 2,
                                              ),
                                            ),
                                            child: avatar(chef, size: 52),
                                          ),
                                          if (isFollowed)
                                            Positioned(
                                              right: -1,
                                              bottom: -1,
                                              child: Container(
                                                width: 18,
                                                height: 18,
                                                decoration: BoxDecoration(
                                                  color: green,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color: Colors.white,
                                                    width: 1.5,
                                                  ),
                                                ),
                                                child: const Icon(
                                                  Icons.check,
                                                  size: 11,
                                                  color: Colors.white,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        nameOf(chef),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: Color(0xff444444),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      highlight(
                        'Công thức thịnh hành',
                        trending,
                        () => setState(() {
                          trending = fetchTrending();
                        }),
                        (data) => SizedBox(
                          height: 220,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: data.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 12),
                            itemBuilder: (context, index) {
                              final recipe = data[index];
                              return SizedBox(
                                width: 190,
                                child: RecipeCard(
                                  recipe: recipe,
                                  imageFirst: true,
                                  onTap: () => openRecipe(context, api, recipe),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      highlight(
                        'Chủ đề hot',
                        tags,
                        () => setState(() {
                          tags = fetchSection('/tags/hot');
                        }),
                        (data) => SizedBox(
                          height: 40,
                          child: ListView(
                            scrollDirection: Axis.horizontal,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(right: 8),
                                child: ChoiceChip(
                                  showCheckmark: false,
                                  label: const Text('Tất cả'),
                                  selected: tag.isEmpty,
                                  selectedColor: green,
                                  backgroundColor: sage,
                                  side: BorderSide.none,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  labelStyle: TextStyle(
                                    fontSize: 13,
                                    fontWeight: tag.isEmpty
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                    color: tag.isEmpty ? Colors.white : green,
                                  ),
                                  onSelected: (_) => setState(() => tag = ''),
                                ),
                              ),
                              for (final entry in data)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: ChoiceChip(
                                    showCheckmark: false,
                                    label: Text('#${entry['name']}'),
                                    selected: tag == entry['name'],
                                    selectedColor: green,
                                    backgroundColor: sage,
                                    side: BorderSide.none,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    labelStyle: TextStyle(
                                      fontSize: 13,
                                      fontWeight: tag == entry['name']
                                          ? FontWeight.w700
                                          : FontWeight.w600,
                                      color: tag == entry['name']
                                          ? Colors.white
                                          : green,
                                    ),
                                    onSelected: (_) => setState(
                                      () => tag = tag == entry['name']
                                          ? ''
                                          : label(entry['name']),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SectionHeading('Khám phá'),
                      RecipeFeed(
                        key: ValueKey((tag, generation)),
                        api: api,
                        tag: tag,
                        embedded: true,
                        gallery: true,
                      ),
                    ],
                  ),
                ),
        ),
      ],
    ),
  );
}

class SectionHeading extends StatelessWidget {
  const SectionHeading(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 10),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 15.5,
        fontWeight: FontWeight.w900,
        color: Color(0xff111111),
        letterSpacing: 0.3,
      ),
    ),
  );
}

class RecipeFeed extends StatefulWidget {
  const RecipeFeed({
    super.key,
    required this.api,
    this.following = false,
    this.tag = '',
    this.embedded = false,
    this.gallery = false,
    this.startId,
  });

  final Api api;
  final bool following;
  final String tag;
  final bool embedded;
  final bool gallery;
  final int? startId;

  @override
  State<RecipeFeed> createState() => _RecipeFeedState();
}

class _RecipeFeedState extends State<RecipeFeed> {
  late Future<Json> first = fetch(widget.startId);
  List<Json> extra = [];
  int? cursor;
  bool hasLoadedMore = false;
  bool loading = false;
  final favoriteByRecipe = <Object, bool>{};
  final updatingFavorites = <Object>{};

  Future<Json> fetch([int? cursor]) async => object(
    await widget.api.get(
      widget.gallery
          ? '/recipes/explore-grid'
          : widget.following
          ? '/recipes/following-feed'
          : '/recipes/explore-feed',
      query: {
        'limit': widget.gallery ? '18' : '12',
        if (widget.tag.isNotEmpty) 'tag': widget.tag,
        if (cursor != null) (widget.gallery ? 'cursor' : 'start_id'): '$cursor',
      },
    ),
  );

  int? nextCursor(Object? value) {
    final parsed = int.tryParse(label(value));
    return parsed != null && parsed > 0 ? parsed : null;
  }

  Future<void> toggleFavorite(Object id, bool favorite) async {
    if (!updatingFavorites.add(id)) return;
    setState(() {});
    final success = await perform(
      context,
      () => widget.api.call(
        favorite ? 'DELETE' : 'POST',
        '/recipes/$id/favorite',
      ),
    );
    if (!mounted) return;
    setState(() {
      updatingFavorites.remove(id);
      if (success) favoriteByRecipe[id] = !favorite;
    });
  }

  Widget feedCard(Json item) {
    final api = widget.api;
    final author = object(item['author']);
    final id = item['id'];
    final initialFavorite = item['is_favorited'] == true;
    final favorite = favoriteByRecipe[id] ?? initialFavorite;
    final likes = int.tryParse(label(item['favorites_count'])) ?? 0;
    final count = favorite == initialFavorite
        ? likes
        : (likes + (favorite ? 1 : -1)).clamp(0, 1 << 30);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (author['id'] != null)
            ListTile(
              leading: avatar(author),
              title: Text(nameOf(author)),
              subtitle: Text(label(author['handle'])),
              onTap: () =>
                  open(context, ProfilePage(api: api, userId: author['id'])),
            ),
          if (imageOf(item).isNotEmpty)
            InkWell(
              onTap: () => openRecipe(context, api, item),
              child: SizedBox(height: 220, child: media(imageOf(item))),
            ),
          ListTile(
            title: Text(titleOf(item)),
            subtitle: label(item['description']).isEmpty
                ? null
                : Text(
                    label(item['description']),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                  ),
            onTap: () => openRecipe(context, api, item),
          ),
          if (id != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(
                children: [
                  TextButton.icon(
                    onPressed: updatingFavorites.contains(id)
                        ? null
                        : () => toggleFavorite(id, favorite),
                    icon: Icon(
                      favorite ? Icons.favorite : Icons.favorite_border,
                    ),
                    label: Text('$count'),
                  ),
                  TextButton.icon(
                    onPressed: () => openRecipeComments(context, api, id),
                    icon: const Icon(Icons.chat_bubble_outline),
                    label: Text(label(item['comments_count'], '0')),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Lưu công thức',
                    onPressed: () => open(
                      context,
                      SaveToCollectionPage(api: api, recipeId: id),
                    ),
                    icon: const Icon(Icons.bookmark_add_outlined),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> more(int next) async {
    if (loading) return;
    setState(() => loading = true);
    try {
      final data = await fetch(next);
      if (!mounted) return;
      final fetchedCursor = nextCursor(data['next_cursor']);
      setState(() {
        extra.addAll(rows(data['items']));
        cursor = fetchedCursor != null && fetchedCursor < next
            ? fetchedCursor
            : null;
        hasLoadedMore = true;
      });
    } catch (error) {
      showError(context, error);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Load(
    future: first,
    retry: () => setState(() {
      first = fetch(widget.startId);
    }),
    builder: (data) {
      final seen = <Object>{};
      final recipes = [...rows(data['items']), ...extra]
          .where((recipe) => recipe['id'] == null || seen.add(recipe['id']))
          .toList();
      final next = hasLoadedMore ? cursor : nextCursor(data['next_cursor']);
      final content = widget.gallery
          ? GridView.builder(
              shrinkWrap: widget.embedded,
              physics: widget.embedded
                  ? const NeverScrollableScrollPhysics()
                  : null,
              padding: widget.embedded
                  ? const EdgeInsets.symmetric(vertical: 10)
                  : const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                crossAxisSpacing: 8,
                mainAxisSpacing: 8,
              ),
              itemCount: recipes.length,
              itemBuilder: (context, index) {
                final item = recipes[index];
                final id = int.tryParse(label(item['id']));
                if (id == null) {
                  return RecipeCard(
                    recipe: item,
                    imageFirst: true,
                    onTap: () => openRecipe(context, widget.api, item),
                  );
                }
                return RecipeCard(
                  recipe: item,
                  imageFirst: true,
                  onTap: () => open(
                    context,
                    Scaffold(
                      appBar: AppBar(title: const Text('Khám phá')),
                      body: RecipeFeed(
                        api: widget.api,
                        tag: widget.tag,
                        startId: id,
                      ),
                    ),
                  ),
                );
              },
            )
          : ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: recipes.length,
              itemBuilder: (context, index) => feedCard(recipes[index]),
            );
      if (recipes.isEmpty) return const EmptyState('Chưa có công thức.');
      return Column(
        mainAxisSize: widget.embedded ? MainAxisSize.min : MainAxisSize.max,
        children: [
          if (widget.embedded) content else Expanded(child: content),
          if (next != null)
            TextButton(
              onPressed: loading ? null : () => more(next),
              child: const Text('Xem thêm'),
            ),
        ],
      );
    },
  );
}

class SearchPage extends StatefulWidget {
  const SearchPage({super.key, required this.api});

  final Api api;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final query = TextEditingController();
  bool people = false;
  Future<Json>? result;
  String term = '';
  int page = 1;

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  void search(String value, [int target = 1]) => setState(() {
    term = value.trim();
    page = target;
    result = term.isEmpty
        ? null
        : widget.api
              .get(
                people ? '/search/users' : '/search/recipes',
                query: {'q': term, 'page': '$page'},
              )
              .then(object);
    // A rejected session can close this route before Load subscribes.
    result?.ignore();
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tìm kiếm')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: query,
            autofocus: true,
            textInputAction: TextInputAction.search,
            onSubmitted: search,
            decoration: InputDecoration(
              hintText: 'Nhập từ khóa',
              suffixIcon: IconButton(
                tooltip: 'Tìm kiếm',
                onPressed: () => search(query.text),
                icon: const Icon(Icons.search),
              ),
            ),
          ),
        ),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Công thức')),
            ButtonSegment(value: true, label: Text('Đầu bếp')),
          ],
          selected: {people},
          onSelectionChanged: (selection) {
            people = selection.single;
            search(query.text);
          },
        ),
        Expanded(
          child: result == null
              ? const EmptyState(
                  'Nhập từ khóa để tìm kiếm.',
                  icon: Icons.search,
                )
              : Load(
                  future: result!,
                  retry: () => search(term, page),
                  builder: (data) {
                    final found = rows(data['items']);
                    final pages =
                        int.tryParse(
                          label(object(data['pagination'])['total_pages']),
                        ) ??
                        1;
                    if (found.isEmpty) {
                      return const EmptyState('Không tìm thấy kết quả.');
                    }
                    return Column(
                      children: [
                        Expanded(
                          child: people
                              ? ListView.builder(
                                  itemCount: found.length,
                                  itemBuilder: (context, index) {
                                    final user = found[index];
                                    return ListTile(
                                      leading: avatar(user),
                                      title: Text(nameOf(user)),
                                      subtitle: Text(
                                        label(
                                          user['handle'] ?? user['username'],
                                        ),
                                      ),
                                      onTap: () => open(
                                        context,
                                        ProfilePage(
                                          api: widget.api,
                                          userId: user['id'],
                                        ),
                                      ),
                                    );
                                  },
                                )
                              : RecipeGrid(
                                  recipes: found,
                                  onOpen: (recipe) =>
                                      openRecipe(context, widget.api, recipe),
                                ),
                        ),
                        if (pages > 1)
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                tooltip: 'Trang trước',
                                onPressed: page > 1
                                    ? () => search(term, page - 1)
                                    : null,
                                icon: const Icon(Icons.chevron_left),
                              ),
                              Text('$page / $pages'),
                              IconButton(
                                tooltip: 'Trang sau',
                                onPressed: page < pages
                                    ? () => search(term, page + 1)
                                    : null,
                                icon: const Icon(Icons.chevron_right),
                              ),
                            ],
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
