import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'pages.dart';
import 'store.dart';
import 'widgets.dart';

const company = 'شركة خيرات الشمال';
const contact = '0770191848';
const dark = Color(0xFF16463A);

final navigator = GlobalKey<NavigatorState>();

void main() => runApp(const App());

void goTo(Widget page) => navigator.currentState!.pushAndRemoveUntil(
    MaterialPageRoute(builder: (_) => page), (_) => false);

Future<void> signOut() async {
  await store.logout();
  goTo(const LoginPage());
}

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: company,
        navigatorKey: navigator,
        debugShowCheckedModeBanner: false,
        locale: const Locale('ar'),
        supportedLocales: const [Locale('ar')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: green, primary: green),
          cardTheme: const CardThemeData(color: Color(0xEBFFFFFF)),
          scaffoldBackgroundColor: const Color(0xFFF4F7F4),
          appBarTheme: const AppBarTheme(
              backgroundColor: green,
              foregroundColor: Colors.white,
              centerTitle: true),
          inputDecorationTheme: const InputDecorationTheme(
              border: OutlineInputBorder(), filled: true, fillColor: Colors.white),
        ),
        home: const Splash(),
        // يغطي البيانات كلها عند انقطاع الإنترنت
        builder: (context, child) => ListenableBuilder(
          listenable: store,
          builder: (context, _) => Stack(children: [
            child!,
            if (store.offline != null) const Offline(),
          ]),
        ),
      );
}

class Offline extends StatefulWidget {
  const Offline({super.key});

  @override
  State<Offline> createState() => _OfflineState();
}

class _OfflineState extends State<Offline> {
  bool _busy = false;

  Future<void> _retry() async {
    setState(() => _busy = true);
    try {
      await store.refresh();
    } catch (_) {
      await signOut();
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => Positioned.fill(
        child: Material(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.wifi_off, size: 64, color: green),
                const SizedBox(height: 12),
                Text(store.offline ?? '', textAlign: TextAlign.center),
                const SizedBox(height: 16),
                _busy
                    ? const CircularProgressIndicator()
                    : FilledButton(
                        onPressed: _retry,
                        child: const Text('إعادة المحاولة')),
                TextButton(
                    onPressed: signOut, child: const Text('تسجيل خروج')),
              ]),
            ),
          ),
        ),
      );
}

class Splash extends StatefulWidget {
  const Splash({super.key});

  @override
  State<Splash> createState() => _SplashState();
}

class _SplashState extends State<Splash> {
  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    var logged = false;
    try {
      final delay = Future<void>.delayed(const Duration(seconds: 2));
      logged = await store.restore();
      await delay;
      if (logged) await store.refresh();
    } catch (_) {
      await store.logout();
      logged = false;
    }
    if (mounted) goTo(logged ? const HomePage() : const LoginPage());
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return Scaffold(
      backgroundColor: dark,
      body: Stack(fit: StackFit.expand, children: [
        Image.asset('assets/splash.jpg',
            fit: size.width / size.height < 0.7 ? BoxFit.cover : BoxFit.contain),
        const Positioned(
          bottom: 48,
          left: 0,
          right: 0,
          child: Center(child: CircularProgressIndicator(color: cream)),
        ),
      ]),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _admin = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final email = _admin ? _email.text.trim() : employeeEmail;
    if (email.isEmpty || _password.text.isEmpty) {
      toast(context, 'أكمل الحقول المطلوبة');
      return;
    }
    setState(() => _busy = true);
    try {
      await store.login(email, _password.text);
      await store.load();
      if (mounted) goTo(const HomePage());
    } catch (e) {
      await store.logout();
      if (mounted) {
        setState(() => _busy = false);
        toast(context, errorText(e));
      }
    }
  }

  Future<void> _reset() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      toast(context, 'اكتب بريدك أولاً');
      return;
    }
    try {
      await store.resetPassword(email);
      if (mounted) {
        toast(context, 'إذا كان البريد مسجلاً فستصلك رسالة (افحص Spam)');
      }
    } catch (e) {
      if (mounted) toast(context, errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: dark,
        body: Container(
          constraints: const BoxConstraints.expand(),
          decoration: backdrop,
          child: SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SegmentedButton<bool>(
                              segments: const [
                                ButtonSegment(
                                    value: false,
                                    icon: Icon(Icons.person),
                                    label: Text('موظف')),
                                ButtonSegment(
                                    value: true,
                                    icon: Icon(Icons.lock),
                                    label: Text('مسؤول')),
                              ],
                              selected: {_admin},
                              onSelectionChanged: (v) => setState(() {
                                _admin = v.first;
                                _password.clear();
                              }),
                            ),
                            const SizedBox(height: 16),
                            if (_admin) ...[
                              TextField(
                                controller: _email,
                                keyboardType: TextInputType.emailAddress,
                                textDirection: TextDirection.ltr,
                                decoration: const InputDecoration(
                                    labelText: 'البريد الإلكتروني'),
                              ),
                              const SizedBox(height: 12),
                            ],
                            TextField(
                              controller: _password,
                              obscureText: true,
                              textDirection: TextDirection.ltr,
                              onSubmitted: (_) => _submit(),
                              decoration: const InputDecoration(
                                  labelText: 'كلمة المرور'),
                            ),
                            const SizedBox(height: 16),
                            _busy
                                ? const Center(
                                    child: CircularProgressIndicator())
                                : FilledButton(
                                    onPressed: _submit,
                                    child: const Text('دخول')),
                            if (_admin)
                              TextButton(
                                  onPressed: _reset,
                                  child: const Text('نسيت كلمة المرور؟')),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> with WidgetsBindingObserver {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _watch();
  }

  // يجلب تعديلات المسؤول كل 30 ثانية ما دام التطبيق مفتوحاً
  void _watch() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _refresh());
  }

  Future<void> _refresh() async {
    try {
      await store.refresh();
    } catch (_) {
      await signOut();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refresh();
      _watch();
    } else if (state == AppLifecycleState.paused) {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _open(BuildContext context, Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: store, builder: _page);

  Widget _page(BuildContext context, Widget? _) {
    const sections = [engineers, null, workers, admins, notes];
    return Scaffold(
      appBar: AppBar(
        title: const Text(company),
        actions: const [
          IconButton(
              tooltip: 'تسجيل خروج',
              onPressed: signOut,
              icon: Icon(Icons.logout)),
        ],
      ),
      body: Centered(
        child: RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(12),
              children: [
                Center(
                  child: Chip(
                      label:
                          Text(store.isAdmin ? 'مسؤول' : 'موظف (تصفح فقط)')),
                ),
                for (final s in sections)
                  _tile(
                    context,
                    s?.icon ?? Icons.warehouse,
                    s?.title ?? 'مزارع الأمهات',
                    s?.subtitle ?? '13 مزرعة وتفاصيل كل موقع',
                    s == null ? const FarmsPage() : ListPage(section: s),
                  ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF0277BD),
                      padding: const EdgeInsets.all(16)),
                  onPressed: () => call(context, contact),
                  icon: const Icon(Icons.call),
                  label: const Text('للاستفسار والتواصل: $contact'),
                ),
              ]),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, IconData icon, String title,
          String subtitle, Widget page) =>
      Card(
        child: ListTile(
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          leading: CircleAvatar(
              backgroundColor: green,
              foregroundColor: cream,
              child: Icon(icon)),
          title: Text(title,
              style: const TextStyle(
                  color: green, fontWeight: FontWeight.bold, fontSize: 18)),
          subtitle: Text(subtitle),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(context, page),
        ),
      );
}
