import 'package:flutter/material.dart';

/// 全 App 唯一色板。取值对齐日历模块（当前顶层视觉基准），全部低饱和。
/// 页面禁止再写 Color(0xFF...) / Colors.pink 等裸色值，一律引用这里的令牌。
class AppColors {
  AppColors._();

  // ===== 背景与表面 =====
  static const Color background = Color(0xFFFDF7F0); // 暖白页面底
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceGlass = Color(0xD1FFFFFF); // 82% 白：日历同款玻璃卡片
  static const Color surfaceSheet = Color(0xF2FFFFFF); // 95% 白：弹窗、底部弹层、返回按钮

  // ===== 主色（日历「保存/记录」粉，低饱和） =====
  static const Color primary = Color(0xFFF8D2DC); // 主操作填充
  static const Color primarySoft = Color(0xFFFFE2E2); // 已记录 / 浅粉底
  static const Color secondary = Color(0xFFB59A9A); // 玫瑰灰：次强调 / 图标

  // ===== 文本（日历棕灰阶） =====
  static const Color textPrimary = Color(0xFF6B5F4F); // 暖棕：正文 / 标题
  static const Color textSecondary = Color(0xFF887882); // 灰紫棕：次级说明
  static const Color textHint = Color(0xFFC9C0C6); // 提示 / 占位

  // ===== 主页（深色背景图）文字 =====
  static const Color homeBackdrop = Color(0xFF1A1A2E); // 主页深色兜底背景
  static const Color textOnDark = Color(0xFFFFFFFF); // 白：昵称 / 选中的导航标签
  static const Color textOnDarkWarm = Color(0xFFEBD9D9); // 淡褐：云按钮文字（干杯 / 抱抱）

  // ===== 主页新场景（Figma「主页面 9」夜色）=====
  static const Color homeNight = Color(0xFF070941); // 深夜空底（背景 fill）
  static const Color homeStar = Color(0xFFFFEA00); // 星星黄

  // ===== 点缀色（与日历页同源） =====
  static const Color sage = Color(0xFFA8C9A8); // 鼠尾草绿：完成 / 分隔条
  static const Color sageSoft = Color(0xFFDEF9F0); // 薄荷：规划
  static const Color gold = Color(0xFFE8C97A); // 暖金：重要日 / 星标
  static const Color goldSoft = Color(0xFFFFFDC4); // 重要日浅底
  static const Color sky = Color(0xFFBED5DB); // 淡蓝：页面大标题
  static const Color babyBlue = Color(0xFFCFE5F8); // 婴儿蓝：按钮底色 / 三态底
  static const Color sand = Color(0xFFF6EFE4); // 暖沙：输入底 / 浅分隔

  // ===== 状态色（低饱和） =====
  static const Color success = Color(0xFF6BA98C);
  static const Color successSoft = Color(0xFFEAF4EE);
  static const Color warning = Color(0xFFC9A45C);
  static const Color warningSoft = Color(0xFFF7F1E3);
  static const Color error = Color(0xFFC97B7B);
  static const Color errorSoft = Color(0xFFF9EDED);

  // ===== 线与阴影 =====
  static const Color border = Color(0xFFE8D9D9);
  static const Color shadow = Color(0x1A000000);

  // ===== 兼容旧名（值已收敛到低饱和，新代码勿用） =====
  static const Color accentBlue = Color(0xFF8FB4C0);
  static const Color accentPurple = Color(0xFFB4A0C8);
  static const Color accentGreen = Color(0xFF8FB99B);
  static const Color accentOrange = Color(0xFFD9B98A);
}
