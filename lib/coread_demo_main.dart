import 'package:flutter/material.dart';
import 'package:lome/pages/coread_shelf_page.dart';

/// 默认离线。联调时显式传入 COREAD_USE_API=true 和个人环境 CLOUD_BASE_URL。
void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    home:
        const bool.fromEnvironment('COREAD_USE_API') &&
                const String.fromEnvironment('CLOUD_BASE_URL') != ''
            ? const CoreadBookshelfPage()
            : CoreadShelfPage.demo(),
  ),
);
