import 'dart:async';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';

import 'api.dart';
import 'comments.dart';
import 'library.dart';
import 'recipes.dart';
import 'ui.dart';

class ReelsPage extends StatefulWidget {
  const ReelsPage({
    super.key,
    required this.api,
    this.startsAt,
    this.openComments = false,
    this.imagePicker,
  });
  final Api api;
  final Object? startsAt;
  final bool openComments;
  final ImagePicker? imagePicker;

  @override
  State<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends State<ReelsPage> {
  static const limit = 10;
  late Future<List<Json>> initial = fetchFirst();
  final List<Json> additional = [];
  int page = 1;
  int active = 0;
  bool hasMore = true;
  bool loading = false;
  bool showingUpload = false;
  final followingByAuthor = <String, bool>{};
  final updatingAuthors = <String>{};

  Future<List<Json>> fetch(int page) => widget.api
      .get('/reels', query: {'page': '$page', 'limit': '$limit'})
      .then(rows);

  Future<List<Json>> fetchFirst() async {
    final id = widget.startsAt;
    if (id != null) return [object(await widget.api.get('/reels/$id'))];
    final found = await fetch(1);
    if (mounted) hasMore = found.length == limit;
    return found;
  }

  void reset() => setState(() {
    additional.clear();
    page = 1;
    active = 0;
    initial = fetchFirst();
    followingByAuthor.clear();
  });

  Future<void> toggleFollow(Object id, bool following) async {
    final key = id.toString();
    if (updatingAuthors.contains(key)) return;
    setState(() => updatingAuthors.add(key));
    final updated = await perform(
      context,
      () => widget.api.call(following ? 'DELETE' : 'POST', '/users/$id/follow'),
    );
    if (!mounted) return;
    setState(() {
      updatingAuthors.remove(key);
      if (updated) followingByAuthor[key] = !following;
    });
  }

  Future<void> loadMore() async {
    if (!hasMore || loading || widget.startsAt != null) return;
    loading = true;
    final current = initial;
    try {
      final found = await fetch(page + 1);
      if (!mounted || current != initial) return;
      setState(() {
        additional.addAll(found);
        page++;
        hasMore = found.length == limit;
      });
    } catch (error) {
      showError(context, error);
    } finally {
      loading = false;
    }
  }

  Future<void> upload() async {
    if (showingUpload) return;
    setState(() => showingUpload = true);
    try {
      final success = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        isDismissible: false,
        enableDrag: false,
        builder: (_) =>
            ReelUploadPage(api: widget.api, imagePicker: widget.imagePicker),
      );
      if (mounted && success == true) reset();
    } finally {
      if (mounted) setState(() => showingUpload = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: const Color(0xff111915),
    body: Stack(
      fit: StackFit.expand,
      children: [
        buildFeed(),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 8, 0),
              child: Row(
                children: [
                  if (widget.startsAt != null)
                    const BackButton(color: Colors.white),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: const Text(
                        'Reels',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w700,
                          fontFamily: 'serif',
                          shadows: [
                            Shadow(color: Colors.black87, blurRadius: 8),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (widget.startsAt == null)
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: Colors.black54,
                        foregroundColor: Colors.white,
                      ),
                      tooltip: 'Đăng video',
                      onPressed: upload,
                      icon: const Icon(Icons.video_call_outlined),
                    ),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                      foregroundColor: Colors.white,
                    ),
                    tooltip: 'Làm mới',
                    onPressed: reset,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );

  Widget buildFeed() => Load(
    future: initial,
    retry: reset,
    builder: (first) {
      final keys = <Object?>{};
      final entries = [
        ...first,
        ...additional,
      ].where((item) => keys.add(item['db_id'])).toList();
      if (entries.isEmpty) {
        return const Center(
          child: Text('Chưa có video.', style: TextStyle(color: Colors.white)),
        );
      }
      return PageView.builder(
        key: ObjectKey(initial),
        scrollDirection: Axis.vertical,
        itemCount: entries.length,
        onPageChanged: (index) {
          setState(() => active = index);
          if (index >= entries.length - 2) unawaited(loadMore());
        },
        itemBuilder: (context, index) {
          final entry = entries[index];
          final author = object(entry['author']);
          final id = author['db_id'] ?? author['id'];
          final key = id?.toString();
          final following =
              followingByAuthor[key] ?? (author['isFollowing'] == true);
          return ReelItem(
            key: ValueKey(entry['db_id']),
            api: widget.api,
            reel: entry,
            active: !showingUpload && active == index,
            initiallyShowComments:
                widget.openComments && widget.startsAt != null,
            followingAuthor: following,
            toggleFollowAuthor:
                id == null ||
                    author['isSelf'] != false ||
                    updatingAuthors.contains(key)
                ? null
                : () => toggleFollow(id, following),
          );
        },
      );
    },
  );
}

class ReelItem extends StatefulWidget {
  const ReelItem({
    super.key,
    required this.api,
    required this.reel,
    required this.active,
    this.followingAuthor = false,
    this.toggleFollowAuthor,
    this.initiallyShowComments = false,
  });
  final Api api;
  final Json reel;
  final bool active;
  final bool followingAuthor;
  final VoidCallback? toggleFollowAuthor;
  final bool initiallyShowComments;

  @override
  State<ReelItem> createState() => _ReelItemState();
}

class _ReelItemState extends State<ReelItem> {
  VideoPlayerController? controller;
  bool viewing = false;
  bool paused = false;
  bool muted = false;
  bool busy = false;
  bool marked = false;
  late Json reel = Map.of(widget.reel);
  String get path => '/reels/${reel['db_id']}';

  @override
  void initState() {
    super.initState();
    if (widget.initiallyShowComments) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showComments();
      });
    }
    final uri = Uri.tryParse(label(reel['videoUrl']));
    if (uri != null && uri.hasScheme) {
      final video = VideoPlayerController.networkUrl(uri);
      controller = video;
      unawaited(initialize(video));
    }
  }

  Future<void> initialize(VideoPlayerController video) async {
    try {
      await video.initialize();
      if (!mounted) return;
      await video.setLooping(true);
      if (!mounted) return;
      setState(() {});
      await updatePlayback();
    } catch (_) {
      if (mounted) setState(() {});
    }
  }

  @override
  void didUpdateWidget(covariant ReelItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active != oldWidget.active) unawaited(updatePlayback());
  }

  Future<void> updatePlayback() async {
    final video = controller;
    if (video == null || !video.value.isInitialized) return;
    try {
      if (widget.active && !paused && !viewing) {
        await video.play();
        if (!marked) {
          marked = true;
          unawaited(
            widget.api
                .call('POST', '$path/view')
                .then<void>((_) {}, onError: (Object _) {}),
          );
        }
      } else {
        await video.pause();
      }
    } catch (_) {
      // A browser can require a tap before playing an audible video.
    }
  }

  Future<void> visit(Widget page) async {
    if (viewing) return;
    viewing = true;
    try {
      await updatePlayback();
      if (mounted) await open(context, page);
    } finally {
      viewing = false;
      if (mounted) await updatePlayback();
    }
  }

  Future<void> showComments() => visit(
    CommentsPage(
      api: widget.api,
      path: '$path/comments',
      reels: true,
      load: () => widget.api.get('$path/comments').then(rows),
    ),
  );

  Future<void> toggleMute(VideoPlayerController video) async {
    final next = !muted;
    if (await perform(context, () async {
          await video.setVolume(next ? 0 : 1);
          return null;
        }) &&
        mounted) {
      setState(() => muted = next);
    }
  }

  Future<void> like() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final result = object(await widget.api.call('POST', '$path/like'));
      if (!mounted) return;
      final liked = result['isLiked'] == true;
      final previous = reel['isLiked'] == true;
      final count = int.tryParse(label(reel['likesCount'])) ?? 0;
      setState(() {
        reel['isLiked'] = liked;
        reel['likesCount'] = previous == liked
            ? count
            : (count + (liked ? 1 : -1)).clamp(0, 1 << 30);
      });
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final video = controller;
    final ready = video?.value.isInitialized == true;
    final author = object(reel['author']);
    final recipe = object(reel['recipe']);
    final authorId = author['db_id'] ?? author['id'];
    final recipeId = recipe['id'];
    final audio = label(
      reel['musicTrack'],
      author.isEmpty ? 'Âm thanh gốc' : 'Âm thanh gốc - ${nameOf(author)}',
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        media(label(reel['posterUrl']), placeholder: Icons.play_circle_outline),
        if (ready && video != null)
          Center(
            child: AspectRatio(
              aspectRatio: video.value.aspectRatio,
              child: VideoPlayer(video),
            ),
          ),
        const DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0x9c000000),
                Colors.transparent,
                Colors.transparent,
                Color(0xb5000000),
              ],
              stops: [0, 0.22, 0.48, 1],
            ),
          ),
        ),
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: ready && video != null
                ? () {
                    setState(() => paused = video.value.isPlaying);
                    unawaited(updatePlayback());
                  }
                : null,
            child: paused
                ? const Icon(Icons.play_arrow, color: Colors.white, size: 54)
                : null,
          ),
        ),
        if (video?.value.hasError == true)
          const Center(
            child: Text(
              'Không phát được video.',
              style: TextStyle(color: Colors.white),
            ),
          ),
        Positioned(
          right: 12,
          top: MediaQuery.paddingOf(context).top + 64,
          child: IconButton.filled(
            tooltip: muted ? 'Bật tiếng' : 'Tắt tiếng',
            style: IconButton.styleFrom(
              backgroundColor: Colors.black54,
              foregroundColor: Colors.white,
              disabledBackgroundColor: Colors.black38,
              disabledForegroundColor: Colors.white54,
            ),
            onPressed: ready && video != null ? () => toggleMute(video) : null,
            icon: Icon(
              muted ? Icons.volume_off_outlined : Icons.volume_up_outlined,
            ),
          ),
        ),
        Positioned(
          left: 16,
          right: 76,
          bottom: 20,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (author.isNotEmpty)
                TextButton(
                  onPressed: authorId == null
                      ? null
                      : () => visit(
                          ProfilePage(api: widget.api, userId: authorId),
                        ),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.zero,
                  ),
                  child: Row(
                    children: [
                      avatar(author, size: 33),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          nameOf(author),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              if (label(reel['caption']).isNotEmpty)
                Text(
                  label(reel['caption']),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 16),
                ),
              if (recipeId != null)
                TextButton.icon(
                  onPressed: () =>
                      visit(RecipePage(api: widget.api, id: recipeId)),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.zero,
                  ),
                  icon: const Icon(Icons.restaurant_menu),
                  label: const Text('Xem công thức'),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(Icons.music_note, size: 16, color: Colors.white),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      audio,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Positioned(
          right: 8,
          bottom: 18,
          child: Column(
            children: [
              if (author['isSelf'] == false && authorId != null)
                IconButton(
                  tooltip: widget.followingAuthor
                      ? 'Bỏ theo dõi tác giả'
                      : 'Theo dõi tác giả',
                  color: Colors.white,
                  onPressed: widget.toggleFollowAuthor,
                  icon: Icon(
                    widget.followingAuthor
                        ? Icons.person_remove_alt_1_outlined
                        : Icons.person_add_alt_1_outlined,
                  ),
                ),
              IconButton(
                tooltip: 'Thích video',
                color: reel['isLiked'] == true
                    ? Colors.redAccent
                    : Colors.white,
                onPressed: busy ? null : like,
                icon: Icon(
                  reel['isLiked'] == true
                      ? Icons.favorite
                      : Icons.favorite_border,
                ),
              ),
              Text(
                label(reel['likesCount'], '0'),
                style: const TextStyle(color: Colors.white),
              ),
              IconButton(
                tooltip: 'Bình luận',
                color: Colors.white,
                icon: const Icon(Icons.chat_bubble_outline),
                onPressed: showComments,
              ),
              Text(
                label(reel['commentsCount'], '0'),
                style: const TextStyle(color: Colors.white),
              ),
              Builder(
                builder: (context) => IconButton(
                  tooltip: 'Chia sẻ video',
                  color: Colors.white,
                  onPressed: () => shareText(
                    context,
                    [
                      label(reel['caption']),
                      shareLink('reel', reel['db_id']) ??
                          label(reel['videoUrl']),
                    ].where((part) => part.isNotEmpty).join('\n'),
                  ),
                  icon: const Icon(Icons.share_outlined),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class ReelUploadPage extends StatefulWidget {
  const ReelUploadPage({super.key, required this.api, this.imagePicker});
  final Api api;
  final ImagePicker? imagePicker;

  @override
  State<ReelUploadPage> createState() => _ReelUploadPageState();
}

class _ReelUploadPageState extends State<ReelUploadPage> {
  final caption = TextEditingController();
  late final recipes = widget.api.get('/recipes/list').then(rows);
  String? recipeId;
  XFile? file;
  String? uploadError;
  bool busy = false;

  @override
  void dispose() {
    caption.dispose();
    super.dispose();
  }

  Future<void> choose() async {
    try {
      final selected = await (widget.imagePicker ?? ImagePicker()).pickVideo(
        source: ImageSource.gallery,
      );
      if (selected != null && mounted) {
        setState(() {
          file = selected;
          uploadError = null;
        });
      }
    } catch (error) {
      if (mounted) showError(context, error);
    }
  }

  Future<void> upload() async {
    final video = file;
    if (video == null || busy) return;
    setState(() {
      busy = true;
      uploadError = null;
    });
    try {
      await widget.api.upload(
        'POST',
        '/reels/upload',
        files: {
          'video': [video],
        },
        fields: {
          if (caption.text.trim().isNotEmpty) 'caption': caption.text.trim(),
          'recipe_id': ?recipeId,
        },
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        busy = false;
        uploadError = error is ApiException
            ? error.message
            : 'Không thể tải video. Vui lòng thử lại.';
      });
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: AnimatedPadding(
      duration: const Duration(milliseconds: 180),
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Đóng bảng đăng video',
                    onPressed: busy ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                  Expanded(
                    child: Text(
                      'Tạo video Reels',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: busy ? null : choose,
                icon: const Icon(Icons.video_library_outlined),
                label: Text(file?.name ?? 'Chọn video'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: caption,
                enabled: !busy,
                maxLines: 3,
                decoration: const InputDecoration(labelText: 'Mô tả video'),
              ),
              const SizedBox(height: 12),
              FutureBuilder(
                future: recipes,
                builder: (context, snapshot) {
                  final entries = snapshot.data ?? [];
                  if (entries.isEmpty) return const SizedBox.shrink();
                  return DropdownButtonFormField<String>(
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Gắn công thức',
                    ),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Không gắn công thức'),
                      ),
                      for (final entry in entries)
                        DropdownMenuItem(
                          value: label(entry['id']),
                          child: Text(
                            titleOf(entry),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: busy
                        ? null
                        : (value) => setState(
                            () => recipeId = value == '' ? null : value,
                          ),
                  );
                },
              ),
              const SizedBox(height: 12),
              if (uploadError case final message?)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    message,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              FilledButton(
                onPressed: file == null || busy ? null : upload,
                child: Text(busy ? 'Đang tải lên…' : 'Đăng video'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
