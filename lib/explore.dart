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
  late Future<List<Object?>> highlights = fetchHighlights();
  Api get api => widget.api;

  Future<List<Object?>> fetchHighlights() => Future.wait([
    api.get('/users/popular-chefs'),
    api.get('/recipes/trending', query: {'limit': '8'}),
    api.get('/tags/hot'),
  ]);

  void reload() => setState(() {
    highlights = fetchHighlights();
    generation++;
  });

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      leadingWidth: 64,
      leading: InkWell(
        onTap: widget.openProfile,
        child: Center(child: avatar(widget.profile, size: 38)),
      ),
      title: Text(nameOf(widget.profile)),
      actions: [
        IconButton(
          tooltip: 'Thông báo',
          onPressed: () => open(
            context,
            NotificationsPage(api: api, userId: widget.profile['id']),
          ),
          icon: const Icon(Icons.notifications_outlined),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton(
      tooltip: 'Đăng công thức',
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
          child: OutlinedButton.icon(
            onPressed: () => open(context, SearchPage(api: api)),
            icon: const Icon(Icons.search),
            label: const Text('Tìm món ăn, nguyên liệu hoặc đầu bếp'),
          ),
        ),
        SegmentedButton<bool>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: false, label: Text('Khám phá')),
            ButtonSegment(value: true, label: Text('Đang theo dõi')),
          ],
          selected: {following},
          onSelectionChanged: (value) =>
              setState(() => following = value.single),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: following
              ? RecipeFeed(api: api, following: true)
              : Load(
                  future: highlights,
                  retry: reload,
                  builder: (data) => RefreshIndicator(
                    onRefresh: () async {
                      reload();
                      await highlights.catchError((Object _) => <Object?>[]);
                    },
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 96),
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        Card(
                          color: const Color(0xffddefe3),
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 12,
                            ),
                            leading: const Icon(
                              Icons.auto_awesome,
                              color: green,
                            ),
                            title: const Text('Hôm nay nấu gì?'),
                            subtitle: const Text(
                              'Chụp nguyên liệu hoặc nhập những gì bạn đang có',
                            ),
                            trailing: const Icon(Icons.arrow_forward),
                            onTap: () => open(context, AiPage(api: api)),
                          ),
                        ),
                        if (rows(data[0]).isNotEmpty) ...[
                          const SectionHeading('Đầu bếp nổi bật'),
                          SizedBox(
                            height: 90,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: rows(data[0]).length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 12),
                              itemBuilder: (context, index) {
                                final chef = rows(data[0])[index];
                                return InkWell(
                                  onTap: () => open(
                                    context,
                                    ProfilePage(api: api, userId: chef['id']),
                                  ),
                                  child: SizedBox(
                                    width: 76,
                                    child: Column(
                                      children: [
                                        avatar(chef, size: 56),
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
                        ],
                        if (rows(data[1]).isNotEmpty) ...[
                          const SectionHeading('Công thức thịnh hành'),
                          SizedBox(
                            height: 186,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: rows(data[1]).length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 10),
                              itemBuilder: (context, index) {
                                final recipe = rows(data[1])[index];
                                return SizedBox(
                                  width: 156,
                                  child: RecipeCard(
                                    recipe: recipe,
                                    onTap: () =>
                                        openRecipe(context, api, recipe),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                        const SectionHeading('Công thức cộng đồng'),
                        if (rows(data[2]).isNotEmpty)
                          Wrap(
                            spacing: 8,
                            children: [
                              ChoiceChip(
                                label: const Text('Tất cả'),
                                selected: tag.isEmpty,
                                onSelected: (_) => setState(() => tag = ''),
                              ),
                              for (final entry in rows(data[2]))
                                ChoiceChip(
                                  label: Text('#${entry['name']}'),
                                  selected: tag == entry['name'],
                                  onSelected: (_) => setState(
                                    () => tag = label(entry['name']),
                                  ),
                                ),
                            ],
                          ),
                        RecipeFeed(
                          key: ValueKey((tag, generation)),
                          api: api,
                          tag: tag,
                          embedded: true,
                        ),
                      ],
                    ),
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
          ?.copyWith(fontWeight: FontWeight.w700),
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
  });

  final Api api;
  final bool following;
  final String tag;
  final bool embedded;

  @override
  State<RecipeFeed> createState() => _RecipeFeedState();
}

class _RecipeFeedState extends State<RecipeFeed> {
  late Future<Json> first = fetch();
  List<Json> extra = [];
  int? cursor;
  bool hasLoadedMore = false;
  bool loading = false;

  Future<Json> fetch([int? cursor]) async => object(
    await widget.api.get(
      widget.following ? '/recipes/following-feed' : '/recipes/explore-feed',
      query: {
        'limit': '12',
        if (widget.tag.isNotEmpty) 'tag': widget.tag,
        if (cursor != null) 'start_id': '$cursor',
      },
    ),
  );

  int? nextCursor(Object? value) {
    final parsed = int.tryParse(label(value));
    return parsed != null && parsed > 0 ? parsed : null;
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
      first = fetch();
    }),
    builder: (data) {
      final seen = <Object>{};
      final recipes = [...rows(data['items']), ...extra]
          .where((recipe) => recipe['id'] == null || seen.add(recipe['id']))
          .toList();
      final next = hasLoadedMore ? cursor : nextCursor(data['next_cursor']);
      final grid = GridView.builder(
        shrinkWrap: widget.embedded,
        physics: widget.embedded ? const NeverScrollableScrollPhysics() : null,
        padding: widget.embedded
            ? const EdgeInsets.symmetric(vertical: 10)
            : const EdgeInsets.all(16),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          mainAxisExtent: 190,
        ),
        itemCount: recipes.length,
        itemBuilder: (context, index) => RecipeCard(
          recipe: recipes[index],
          onTap: () => openRecipe(context, widget.api, recipes[index]),
        ),
      );
      if (recipes.isEmpty) return const EmptyState('Chưa có công thức.');
      return Column(
        mainAxisSize: widget.embedded ? MainAxisSize.min : MainAxisSize.max,
        children: [
          if (widget.embedded) grid else Expanded(child: grid),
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
