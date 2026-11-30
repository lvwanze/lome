import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lome/pages/dev/app_gallery_page.dart';

/// 组件库独立入口：flutter run -t lib/gallery_main.dart
void main() => runApp(const GalleryApp());

class GalleryApp extends StatelessWidget {
  const GalleryApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LOME 组件预览',
      theme: ThemeData(
        primarySwatch: Colors.pink,
        useMaterial3: true,
        textTheme: GoogleFonts.caveatTextTheme(),
      ),
      home: const AppGalleryPage(),
      debugShowCheckedModeBanner: false,
    );
  }
}
