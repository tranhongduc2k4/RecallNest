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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leadingWidth: 64,
      leading: InkWell(
        onTap: widget.openProfile,
        borderRadius: BorderRadius.circular(28),
        child: Center(child: avatar(widget.profile, size: 42)),
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Chào bạn',
            style: TextStyle(
              color: green,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            nameOf(widget.profile),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 10),
          child: IconButton.filledTonal(
            tooltip: 'Thông báo',
            onPressed: () => open(
              context,
              NotificationsPage(api: api, userId: widget.profile['id']),
            ),
            icon: const Icon(Icons.notifications_none_rounded),
          ),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton(
      tooltip: 'Đăng công thức',
      backgroundColor: green,
      foregroundColor: Colors.white,
      shape: const CircleBorder(),
      onPressed: () async {
        if (await open<bool>(context, RecipeEditor(api: api)) == true &&
            mounted) {
          reload();
        }
      },
      child: const Icon(Icons.add),
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Material(
            color: const Color(0xffeef3ec),
            borderRadius: BorderRadius.circular(24),
            clipBehavior: Clip.antiAlias,
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () => open(context, SearchPage(api: api)),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 13,
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.search_rounded, color: green),
                          SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Tìm món ăn, nguyên liệu hoặc đầu bếp',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: IconButton.filledTonal(
                    tooltip: 'Gợi ý món bằng AI',
                    onPressed: () => open(context, AiPage(api: api)),
                    icon: const Icon(Icons.document_scanner_outlined),
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<bool>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: sage,
                selectedForegroundColor: green,
                side: const BorderSide(color: hairline),
              ),
              segments: const [
                ButtonSegment(value: false, label: Text('Cộng đồng')),
                ButtonSegment(value: true, label: Text('Đang theo dõi')),
              ],
              selected: {following},
              onSelectionChanged: (value) =>
                  setState(() => following = value.single),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: following
              ? RecipeFeed(api: api, following: true)
              : RefreshIndicator(
                  onRefresh: reload,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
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
                            title: 'Hôm nay nấu gì?',
                            action: 'Khám phá gợi ý AI',
                            icon: Icons.auto_awesome_outlined,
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
                          height: 90,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: data.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 12),
                            itemBuilder: (context, index) {
                              final chef = data[index];
                              return InkWell(
                                onTap: () => open(
                                  context,
                                  ProfilePage(api: api, userId: chef['id']),
                                ),
                                child: SizedBox(
                                  width: 76,
                                  child: Column(
                                    children: [
                                      DecoratedBox(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: sage,
                                            width: 2,
                                          ),
                                        ),
                                        child: Padding(
                                          padding: const EdgeInsets.all(3),
                                          child: avatar(chef, size: 49),
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        nameOf(chef),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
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
                          height: 198,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: data.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 10),
                            itemBuilder: (context, index) {
                              final recipe = data[index];
                              return SizedBox(
                                width: 172,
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
                        'Chủ đề',
                        tags,
                        () => setState(() {
                          tags = fetchSection('/tags/hot');
                        }),
                        (data) => Wrap(
                          spacing: 8,
                          children: [
                            ChoiceChip(
                              label: const Text('Tất cả'),
                              selected: tag.isEmpty,
                              onSelected: (_) => setState(() => tag = ''),
                            ),
                            for (final entry in data)
                              ChoiceChip(
                                label: Text('#${entry['name']}'),
                                selected: tag == entry['name'],
                                onSelected: (_) =>
                                    setState(() => tag = label(entry['name'])),
                              ),
                          ],
                        ),
                      ),
                      const SectionHeading('Công thức cộng đồng'),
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
    padding: const EdgeInsets.only(top: 18, bottom: 10),
    child: Text(
      text,
      style: Theme.of(context).textTheme.titleLarge
          ?.copyWith(fontFamily: 'serif', fontWeight: FontWeight.w700),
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
