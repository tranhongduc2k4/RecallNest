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
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        indicatorColor: sage,
        height: 62,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? green
                : const Color(0xff888888),
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: states.contains(WidgetState.selected)
                ? green
                : const Color(0xff888888),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xfff8fafc),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(15)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: Color(0xffe2e8f0), width: 1.4),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: green, width: 1.6),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: green,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: const TextStyle(
            fontSize: 15.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      cardTheme: CardThemeData(
        color: linen,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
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
    backgroundColor: Colors.white,
    body: ListView(
      padding: EdgeInsets.zero,
      children: [
        Container(
          padding: EdgeInsets.fromLTRB(
            22,
            MediaQuery.paddingOf(context).top + 18,
            22,
            20,
          ),
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xff144323), Color(0xff0a2312)],
            ),
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: const Color(0x29ffffff),
                  border: Border.all(color: const Color(0x40ffffff)),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.auto_awesome,
                      size: 12,
                      color: Color(0xff4ade80),
                    ),
                    SizedBox(width: 5),
                    Text(
                      'TRỢ LÝ ẨM THỰC THÔNG MINH',
                      style: TextStyle(
                        color: Color(0xffecfdf5),
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: green,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x40000000),
                          blurRadius: 8,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.restaurant_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'RecallNest',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 25,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.4,
                          ),
                        ),
                        Text(
                          'Nấu ngon hơn mỗi ngày cùng AI',
                          style: TextStyle(
                            color: Color(0xe0ffffff),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _AuthFeaturePill(
                    icon: Icons.camera_alt_outlined,
                    label: 'Quét nguyên liệu',
                  ),
                  _AuthFeaturePill(
                    icon: Icons.local_fire_department_outlined,
                    label: 'Gợi ý món chuẩn',
                  ),
                  _AuthFeaturePill(
                    icon: Icons.people_outline,
                    label: 'Cộng đồng bếp',
                  ),
                ],
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 16),
          child: AutofillGroup(
            child: Form(
              key: form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xfff1f5f3),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        for (final item in [
                          (false, 'Đăng nhập'),
                          (true, 'Đăng ký'),
                        ])
                          Expanded(
                            child: GestureDetector(
                              onTap: busy ? null : () => changeMode(item.$1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: register == item.$1
                                      ? Colors.white
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(13),
                                  boxShadow: register == item.$1
                                      ? const [
                                          BoxShadow(
                                            color: Color(0x140f172a),
                                            blurRadius: 6,
                                            offset: Offset(0, 2),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Text(
                                  item.$2,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: register == item.$1
                                        ? FontWeight.w800
                                        : FontWeight.w700,
                                    color: register == item.$1 ? ink : muted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    register ? 'Tạo tài khoản mới' : 'Chào mừng trở lại!',
                    style: const TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                      color: ink,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    register
                        ? 'Tham gia cộng đồng yêu bếp và nhận gợi ý công thức từ AI.'
                        : 'Đăng nhập để tiếp tục lưu công thức và khám phá món ngon.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: muted,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: username,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    validator: requiredInput,
                    decoration: const InputDecoration(
                      labelText: 'Tên đăng nhập',
                      hintText: 'Nhập tên đăng nhập của bạn',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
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
                      hintText: register
                          ? 'Tạo mật khẩu bảo mật'
                          : 'Nhập mật khẩu',
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: showPassword
                            ? 'Ẩn mật khẩu'
                            : 'Hiện mật khẩu',
                        onPressed: () =>
                            setState(() => showPassword = !showPassword),
                        icon: Icon(
                          showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                  ),
                  if (register) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: confirmation,
                      obscureText: !showPassword,
                      onFieldSubmitted: (_) => submit(),
                      validator: (value) => value != password.text
                          ? 'Mật khẩu xác nhận chưa khớp.'
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Xác nhận mật khẩu',
                        hintText: 'Nhập lại mật khẩu',
                        prefixIcon: Icon(Icons.verified_user_outlined),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: busy ? null : submit,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        busy
                            ? 'Đang xử lý…'
                            : (register ? 'Tạo tài khoản' : 'Đăng nhập'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        register ? 'Đã có tài khoản?' : 'Chưa có tài khoản?',
                        style: const TextStyle(color: muted, fontSize: 13.5),
                      ),
                      TextButton(
                        onPressed: busy ? null : () => changeMode(!register),
                        child: Text(
                          register ? 'Đăng nhập ngay' : 'Đăng ký miễn phí',
                          style: const TextStyle(
                            color: green,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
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

class _AuthFeaturePill extends StatelessWidget {
  const _AuthFeaturePill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: const Color(0x59000000),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: const Color(0xffbbf7d0)),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xffe2f8e9),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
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
