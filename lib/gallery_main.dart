import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lome/pages/dev/app_gallery_page.dart';
import 'package:lome/pages/dev/letter_rive_demo_page.dart';

/// 组件库独立入口：flutter run -t lib/gallery_main.dart
void main() => runApp(const GalleryApp());

class GalleryApp extends StatelessWidget {
  const GalleryApp({super.key});

  @override
  Widget build(BuildContext context) {
    // 与主 App 一致：中文统一为思源黑体，只替换字体家族。
    final ThemeData baseTheme = ThemeData(
      primarySwatch: Colors.pink,
      useMaterial3: true,
    );
    return MaterialApp(
      title: 'LOME 组件预览',
      theme: baseTheme.copyWith(
        textTheme: GoogleFonts.notoSansScTextTheme(baseTheme.textTheme),
      ),
      home: const AppGalleryPage(),
      routes: {
        '/letter-demo': (context) => const LetterRiveDemoPage(),
      },
      debugShowCheckedModeBanner: false,
    );
  }
}
