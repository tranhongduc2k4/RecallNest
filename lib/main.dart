import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'api.dart';
import 'explore.dart';
import 'library.dart';
import 'recipes.dart';
import 'reels.dart';
import 'ui.dart';

void main() => runApp(const RecallNest());

class RecallNest extends StatefulWidget {
  const RecallNest({super.key, this.api});

  final Api? api;

  @override
  State<RecallNest> createState() => _RecallNestState();
}

class _RecallNestState extends State<RecallNest> {
  late final Api api = widget.api ?? Api();
  late Future<Json?> session = api.restore();
  final navigatorKey = GlobalKey<NavigatorState>();
  late final StreamSubscription<void> expiredSubscription;

  @override
  void initState() {
    super.initState();
    expiredSubscription = api.sessionExpired.listen((_) => returnToSignIn());
  }

  void returnToSignIn() {
    if (!mounted) return;
    navigatorKey.currentState?.popUntil((route) => route.isFirst);
    setState(() {
      session = Future.value(null);
    });
  }

  @override
  void dispose() {
    unawaited(expiredSubscription.cancel());
    if (widget.api == null) api.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: navigatorKey,
    title: 'RecallNest',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: green,
        primary: green,
        surface: linen,
      ),
      scaffoldBackgroundColor: canvas,
      appBarTheme: const AppBarTheme(
        backgroundColor: canvas,
        foregroundColor: ink,
        surfaceTintColor: Colors.transparent,
      ),
      navigationBarTheme: const NavigationBarThemeData(
        backgroundColor: linen,
        surfaceTintColor: Colors.transparent,
        indicatorColor: sage,
        height: 66,
        labelTextStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: linen,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: hairline),
        ),
      ),
      cardTheme: CardThemeData(
        color: linen,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: hairline),
        ),
      ),
    ),
    builder: (context, child) {
      if (!kIsWeb) return child!;
      return ColoredBox(
        color: const Color(0xffe8f0e9),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                boxShadow: [
                  BoxShadow(
                    color: Color(0x14254b37),
                    blurRadius: 36,
                    spreadRadius: 4,
                  ),
                ],
              ),
              child: child,
            ),
          ),
        ),
      );
    },
    home: Load<Json?>(
      future: session,
      retry: () => setState(() {
        session = api.restore();
      }),
      builder: (profile) => profile == null
          ? AuthPage(
              api: api,
              onSession: (data) => setState(() {
                session = Future.value(data);
              }),
            )
          : Home(
              api: api,
              profile: profile,
              onSignOut: () async {
                await api.signOut();
                returnToSignIn();
              },
            ),
    ),
  );
}

class AuthPage extends StatefulWidget {
  const AuthPage({super.key, required this.api, required this.onSession});

  final Api api;
  final ValueChanged<Json> onSession;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final form = GlobalKey<FormState>();
  final username = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  bool register = false;
  bool busy = false;
  bool showPassword = false;

  @override
  void dispose() {
    username.dispose();
    password.dispose();
    confirmation.dispose();
    super.dispose();
  }

  void changeMode(bool value) {
    if (value == register) return;
    form.currentState?.reset();
    password.clear();
    confirmation.clear();
    setState(() {
      register = value;
      showPassword = false;
    });
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    setState(() => busy = true);
    try {
      if (register) {
        await widget.api.call(
          'POST',
          '/auth/register',
          body: {'username': username.text.trim(), 'password': password.text},
        );
        if (!mounted) return;
        changeMode(false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Đăng ký thành công. Bạn có thể đăng nhập.'),
          ),
        );
      } else {
        final profile = await widget.api.signIn(
          username.text.trim(),
          password.text,
        );
        if (mounted) widget.onSession(profile);
      }
    } catch (error) {
      if (mounted) showError(context, error);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String? requiredInput(String? value) => value == null || value.trim().isEmpty
      ? 'Vui lòng nhập thông tin này.'
      : null;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            padding: const EdgeInsets.fromLTRB(26, 30, 26, 29),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xff173b2c), Color(0xff326d50)],
              ),
              borderRadius: BorderRadius.all(Radius.circular(26)),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.restaurant_menu_rounded,
                  color: Color(0xfff4dfae),
                  size: 32,
                ),
                SizedBox(height: 24),
                Text(
                  'RecallNest',
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'serif',
                    fontSize: 43,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 6),
                Text(
                  'Nấu ngon hơn mỗi ngày cùng AI',
                  style: TextStyle(color: Color(0xffd1eedf), fontSize: 16),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: AutofillGroup(
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: false, label: Text('Đăng nhập')),
                        ButtonSegment(value: true, label: Text('Đăng ký')),
                      ],
                      selected: {register},
                      onSelectionChanged: busy
                          ? null
                          : (selected) => changeMode(selected.single),
                      showSelectedIcon: false,
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      controller: username,
                      autofillHints: const [AutofillHints.username],
                      textInputAction: TextInputAction.next,
                      validator: requiredInput,
                      decoration: const InputDecoration(
                        labelText: 'Tên đăng nhập',
                        prefixIcon: Icon(Icons.person_outline),
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: password,
                      autofillHints: [
                        register
                            ? AutofillHints.newPassword
                            : AutofillHints.password,
                      ],
                      obscureText: !showPassword,
                      validator: requiredInput,
                      onFieldSubmitted: register ? null : (_) => submit(),
                      decoration: InputDecoration(
                        labelText: 'Mật khẩu',
                        prefixIcon: const Icon(Icons.lock_outline),
                        suffixIcon: IconButton(
                          tooltip: showPassword
                              ? 'Ẩn mật khẩu'
                              : 'Hiện mật khẩu',
                          onPressed: () =>
                              setState(() => showPassword = !showPassword),
                          icon: Icon(
                            showPassword
                                ? Icons.visibility_off
                                : Icons.visibility,
                          ),
                        ),
                      ),
                    ),
                    if (register) ...[
                      const SizedBox(height: 14),
                      TextFormField(
                        controller: confirmation,
                        obscureText: !showPassword,
                        onFieldSubmitted: (_) => submit(),
                        validator: (value) => value != password.text
                            ? 'Mật khẩu xác nhận chưa khớp.'
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Xác nhận mật khẩu',
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: busy ? null : submit,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          busy
                              ? 'Đang xử lý…'
                              : (register ? 'Tạo tài khoản' : 'Đăng nhập'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class Home extends StatefulWidget {
  const Home({
    super.key,
    required this.api,
    required this.profile,
    required this.onSignOut,
  });

  final Api api;
  final Json profile;
  final Future<void> Function() onSignOut;

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int tab = 0;
  late Json profile = widget.profile;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) return;
    final query = Uri.base.queryParameters;
    final page = switch (query) {
      {'recipe': final id} when int.tryParse(id) != null => RecipePage(
        api: widget.api,
        id: id,
      ),
      {'reel': final id} when int.tryParse(id) != null => ReelsPage(
        api: widget.api,
        startsAt: id,
      ),
      {'chef': final id} when int.tryParse(id) != null => ProfilePage(
        api: widget.api,
        userId: id,
      ),
      _ => null,
    };
    if (page != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) open(context, page);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final api = widget.api;
    return Scaffold(
      body: switch (tab) {
        0 => ExplorePage(
          api: api,
          profile: profile,
          openProfile: () => setState(() => tab = 3),
        ),
        1 => ReelsPage(api: api),
        2 => NotebookPage(api: api),
        _ => ProfilePage(
          api: api,
          onChanged: (data) => setState(() => profile = data),
          onSignOut: widget.onSignOut,
        ),
      },
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (index) => setState(() => tab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: 'Khám phá',
          ),
          NavigationDestination(
            icon: Icon(Icons.play_circle_outline),
            selectedIcon: Icon(Icons.play_circle),
            label: 'Reels',
          ),
          NavigationDestination(
            icon: Icon(Icons.book_outlined),
            selectedIcon: Icon(Icons.book),
            label: 'Sổ tay',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Tài khoản',
          ),
        ],
      ),
    );
  }
}
