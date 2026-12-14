import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_colors.dart';

class AppTextStyles {
  AppTextStyles._();

  static const double spacingXS = 4.0;
  static const double spacingS = 8.0;
  static const double spacingM = 16.0;
  static const double spacingL = 24.0;
  static const double spacingXL = 32.0;

  static TextStyle get heroDate => GoogleFonts.caveat(
    fontSize: 24,
    fontWeight: FontWeight.w600,
    color: AppColors.textPrimary,
  );

  static TextStyle get heroTitle => GoogleFonts.caveat(
    fontSize: 30,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  static TextStyle get title => GoogleFonts.notoSansSc(
    fontSize: 18,
    fontWeight: FontWeight.w700,
    color: AppColors.textPrimary,
  );

  /// 页面大标题（思源黑体 · 大厂标准无衬线）：白色 + 极轻投影，保证浅色壁纸上可读。
  static TextStyle get pageTitle => GoogleFonts.notoSansSc(
    fontSize: 30,
    fontWeight: FontWeight.w500,
    color: Colors.white,
    letterSpacing: 2,
    height: 1.25,
    shadows: const [
      Shadow(color: Color(0x26000000), blurRadius: 6, offset: Offset(0, 1)),
      Shadow(color: Color(0x14000000), blurRadius: 2, offset: Offset(0, 1)),
    ],
  );

  /// 弹窗标题（20 / w500 / 暖棕）
  static TextStyle get dialogTitle => GoogleFonts.notoSansSc(
    fontSize: 20,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  /// 卡片标题（18 / w500 / 暖棕）
  static TextStyle get cardTitle => GoogleFonts.notoSansSc(
    fontSize: 18,
    fontWeight: FontWeight.w500,
    color: AppColors.textPrimary,
  );

  static TextStyle get body => GoogleFonts.notoSansSc(
    fontSize: 14,
    color: AppColors.textSecondary,
    height: 1.45,
  );

  static TextStyle get caption =>
      GoogleFonts.notoSansSc(fontSize: 12, color: AppColors.textHint);

  static TextStyle get navLabel => GoogleFonts.notoSansSc(
    fontSize: 13,
    fontWeight: FontWeight.w600,
    color: AppColors.textSecondary,
  );
}
