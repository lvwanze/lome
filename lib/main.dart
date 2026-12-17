import 'package:flutter/material.dart';
import 'package:rive/rive.dart';
import 'package:lome/services/auth_service.dart';
import 'package:google_fonts/google_fonts.dart';
import 'pages/login_page.dart';
import 'pages/home_page.dart';
import 'pages/bind_success_page.dart';
import 'package:lome/pages/calendar_home_page.dart';
import 'pages/dev/app_gallery_page.dart';
import 'pages/slow_letter_editor_page.dart';
import 'pages/home_scene_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // 预载 Rive 原生运行时；失败时角色组件会静默回退到占位，不影响 App 启动。
  await RiveNative.init();
  await AuthService.init();
  runApp(const LomeApp());
}

class LomeApp extends StatelessWidget {
  const LomeApp({super.key});

  @override
  Widget build(BuildContext context) {
    // 全 App 中文统一为思源黑体：仅替换字体家族，字号 / 字重 / 颜色不动。
    final ThemeData baseTheme = ThemeData(
      primarySwatch: Colors.pink,
      useMaterial3: true,
    );
    return MaterialApp(
      title: 'Lome',
      theme: baseTheme.copyWith(
        textTheme: GoogleFonts.notoSansScTextTheme(baseTheme.textTheme),
      ),
      initialRoute: '/splash',
      routes: {
        '/splash': (context) => const SplashCheck(),
        '/login': (context) => const LoginPage(),
        // 新主页场景（Figma「主页面 9」）已接替 /home；旧主页暂留 /home_old 备对照。
        '/home': (context) => const HomeScenePage(),
        '/home_old': (context) => const HomePage(),
        '/calendar': (context) => const CalendarPage(),
        '/slow-letter-editor': (context) => const SlowLetterEditorPage(),
        '/gallery': (context) => const AppGalleryPage(),
        // 新主页场景预览别名（保留给旧链接 / 预览脚本用）。
        '/home_scene': (context) => const HomeScenePage(),
        '/bind_success': (context) {
          final args = ModalRoute.of(context)!.settings.arguments as String?;
          return BindSuccessPage(partnerNickname: args ?? '伴侣');
        },
      },
      debugShowCheckedModeBanner: false,
    );
  }
}

class SplashCheck extends StatefulWidget {
  const SplashCheck({super.key});

  @override
  State<SplashCheck> createState() => _SplashCheckState();
}

class _SplashCheckState extends State<SplashCheck> {
  @override
  void initState() {
    super.initState();
    _checkLogin();
  }

  Future<void> _checkLogin() async {
    final isLoggedIn = AuthService().isLoggedIn();
    await Future.delayed(const Duration(seconds: 1));

    if (!mounted) return;

    if (isLoggedIn) {
      Navigator.pushReplacementNamed(context, '/home');
    } else {
      Navigator.pushReplacementNamed(context, '/login');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDF7F0),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: Colors.pink.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.favorite,
                size: 40,
                color: Colors.pink.shade300,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Lome',
              style: const TextStyle(fontSize: 32, color: Color(0xFF5D4E3C)),
            ),
            const SizedBox(height: 10),
            const CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
