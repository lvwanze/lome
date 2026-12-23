import 'package:flutter/material.dart';

/// 慢信外观映射层。
///
/// 后端 `slow_letter_core.js` 的 APPEARANCE_OPTIONS 将外观固定为 4 个
/// `*_v1` 字段（stampId / paperId / sealId / envelopeId，各 4 个取值），
/// 且严格校验 `Object.keys(appearance).length === 4`，因此字段 ID 不能改。
///
/// 队友新素材（assets/letter/ 下 16 个 SVG + assets/rive/letter.riv 的
/// 16 个画板）采用「4 主题信纸 × 4 封口贴」命名。本文件把两套命名对齐：
/// 对外仍发送 / 接收 `*_v1` ID，对内统一解析成新素材路径与画板名。
///
/// 字段 → 素材的对应关系：
/// - envelopeId → 信封主题（决定 Rive 画板主题 + 合上/打开信封 SVG）
/// - sealId     → 封口贴（决定 Rive 画板封口贴 + 封口贴 SVG + 揭下性格）
/// - paperId    → 信纸（信纸 SVG，拉出后由 Flutter 叠层接管内容渲染）
/// - stampId    → 邮票（新素材无邮票，编辑器已不提供邮票选项；仅在后端契约中保留 ID）
class LetterAppearance {
  const LetterAppearance._();

  /// 与后端 APPEARANCE 默认值保持一致。
  static const Map<String, String> defaults = <String, String>{
    'stampId': 'stamp_default_v1',
    'paperId': 'paper_default_v1',
    'sealId': 'seal_default_v1',
    'envelopeId': 'envelope_default_v1',
  };

  /// 编辑器展示顺序，与后端 APPEARANCE_OPTIONS 的取值域一致。
  static const Map<String, List<String>> optionIds = <String, List<String>>{
    'stamp': <String>[
      'stamp_default_v1',
      'stamp_sakura_v1',
      'stamp_ginkgo_v1',
      'stamp_sunrise_v1',
    ],
    'paper': <String>[
      'paper_default_v1',
      'paper_rose_v1',
      'paper_sky_v1',
      'paper_mint_v1',
    ],
    'seal': <String>[
      'seal_default_v1',
      'seal_sakura_v1',
      'seal_ginkgo_v1',
      'seal_sunrise_v1',
    ],
    'envelope': <String>[
      'envelope_default_v1',
      'envelope_rose_v1',
      'envelope_sky_v1',
      'envelope_mint_v1',
    ],
  };

  /// 4 个信封主题（Rive 画板名前缀、assets/letter/envelope/ 文件名前缀）。
  static const List<String> themes = <String>['日子沉淀', '寸不已', '哲思', '星星日'];

  /// 4 个封口贴（Rive 画板名后缀、assets/letter/seal/ 文件名前缀）。
  static const List<String> seals = <String>['小火苗', '四叶草', '栗子', '糖屑纸杯蛋糕'];

  /// 4 张信纸（assets/letter/paper/ 文件名前缀）。
  static const List<String> papers = <String>['信纸白', '信纸棕', '信纸绿', '信纸蓝'];

  /// envelopeId → 主题名。
  static const Map<String, String> themeOfEnvelope = <String, String>{
    'envelope_default_v1': '日子沉淀',
    'envelope_rose_v1': '寸不已',
    'envelope_sky_v1': '哲思',
    'envelope_mint_v1': '星星日',
  };

  /// sealId → 封口贴名。
  static const Map<String, String> sealOfId = <String, String>{
    'seal_default_v1': '小火苗',
    'seal_sakura_v1': '四叶草',
    'seal_ginkgo_v1': '栗子',
    'seal_sunrise_v1': '糖屑纸杯蛋糕',
  };

  /// paperId → 信纸名。
  static const Map<String, String> paperOfId = <String, String>{
    'paper_default_v1': '信纸白',
    'paper_rose_v1': '信纸棕',
    'paper_sky_v1': '信纸绿',
    'paper_mint_v1': '信纸蓝',
  };

  static String themeOf(String? envelopeId) =>
      themeOfEnvelope[envelopeId] ?? themes.first;

  static String sealOf(String? sealId) => sealOfId[sealId] ?? seals.first;

  static String paperOf(String? paperId) => paperOfId[paperId] ?? papers.first;

  /// 16 画板名：`<主题>-<封口贴>`，与 letter.riv 的 artboard 名一致。
  static String artboardOf({String? envelopeId, String? sealId}) =>
      '${themeOf(envelopeId)}-${sealOf(sealId)}';

  /// 合上状态信封 SVG（列表页 / 首页来信预览用）。
  static String closedEnvelopeSvg(String? envelopeId) =>
      'assets/letter/envelope/${themeOf(envelopeId)}-合上.svg';

  /// 打开状态信封 SVG。
  static String openEnvelopeSvg(String? envelopeId) =>
      'assets/letter/envelope/${themeOf(envelopeId)}-打开.svg';

  /// 信封「前层」（前兜）：与打开态 SVG 同坐标系 1393×1291，
  /// 叠在真信纸之上，让信纸视觉上夹在前层与信封后层之间。
  static String frontLayerSvg(String? envelopeId) =>
      'assets/letter/envelope/${themeOf(envelopeId)}-前层.svg';

  /// 信纸 SVG。
  static String paperSvg(String? paperId) =>
      'assets/letter/paper/${paperOf(paperId)}.svg';

  /// 封口贴 SVG。
  static String sealSvg(String? sealId) =>
      'assets/letter/seal/${sealOf(sealId)}.svg';

  /// 从后端返回的 appearance 对象安全解析出 4 个字段。
  /// 任何异常 / 缺失字段都回退到 defaults，保证老数据也能正常显示。
  static Map<String, String> parse(Object? raw) {
    final result = <String, String>{...defaults};
    if (raw is Map) {
      for (final key in defaults.keys) {
        final value = raw[key];
        if (value is String && value.isNotEmpty) result[key] = value;
      }
    }
    return result;
  }

  /// 编辑器展示用的名称与色标。名称跟随队友新素材语义，ID 保持 `*_v1`。
  static String labelOf(String type, String id) {
    final index = optionIds[type]?.indexOf(id) ?? -1;
    if (index < 0) return '默认';
    switch (type) {
      case 'stamp':
        return const <String>['初春', '山茶', '银杏', '晨光'][index];
      case 'paper':
        return papers[index];
      case 'seal':
        return seals[index];
      default:
        return themes[index];
    }
  }

  static Color colorOf(String type, String id) {
    final index = optionIds[type]?.indexOf(id) ?? -1;
    if (index < 0) return const Color(0xFFEABFC0);
    switch (type) {
      case 'paper':
        return const <Color>[
          Color(0xFFF4EBDD),
          Color(0xFFC8A98A),
          Color(0xFFBFD8CB),
          Color(0xFFDCE9EE),
        ][index];
      case 'seal':
        return const <Color>[
          Color(0xFFF99A51),
          Color(0xFF8FBF6A),
          Color(0xFFB5794E),
          Color(0xFFEABFC0),
        ][index];
      case 'envelope':
        return const <Color>[
          Color(0xFFBDE277),
          Color(0xFFEABFC0),
          Color(0xFFC9B6D8),
          Color(0xFF9EC5E8),
        ][index];
      default:
        return const <Color>[
          Color(0xFFEABFC0),
          Color(0xFFD98B91),
          Color(0xFFD6B45D),
          Color(0xFFE6A27A),
        ][index];
    }
  }

  /// 编辑器外观选择器每一项对应的预览素材（队友新 SVG）。
  static String previewAsset(String type) {
    switch (type) {
      case 'paper':
        return 'assets/letter/paper/信纸白.svg';
      case 'seal':
        return 'assets/letter/seal/小火苗.svg';
      case 'envelope':
        return 'assets/letter/envelope/日子沉淀-合上.svg';
      default:
        return closedEnvelopeSvg(null);
    }
  }

  /// 某个具体选项 ID 对应的素材，用于选择弹窗与选中态展示。
  /// `*_v1` ID 出自 [optionIds]，与新素材按序一一对应。
  static String optionAsset(String type, String id) {
    final index = optionIds[type]?.indexOf(id) ?? -1;
    if (index < 0) return previewAsset(type);
    switch (type) {
      case 'paper':
        return 'assets/letter/paper/${papers[index]}.svg';
      case 'seal':
        return 'assets/letter/seal/${seals[index]}.svg';
      case 'envelope':
        return 'assets/letter/envelope/${themes[index]}-合上.svg';
      default:
        return closedEnvelopeSvg(null);
    }
  }
}

/// 一封信的完整外观，供各页面直接取用。
class LetterStyle {
  const LetterStyle(this.values);

  factory LetterStyle.parse(Object? raw) =>
      LetterStyle(LetterAppearance.parse(raw));

  final Map<String, String> values;

  String get stampId => values['stampId']!;
  String get paperId => values['paperId']!;
  String get sealId => values['sealId']!;
  String get envelopeId => values['envelopeId']!;

  String get theme => LetterAppearance.themeOf(envelopeId);
  String get seal => LetterAppearance.sealOf(sealId);
  String get paper => LetterAppearance.paperOf(paperId);
  String get artboard =>
      LetterAppearance.artboardOf(envelopeId: envelopeId, sealId: sealId);
  String get closedEnvelopeSvg =>
      LetterAppearance.closedEnvelopeSvg(envelopeId);
  String get openEnvelopeSvg => LetterAppearance.openEnvelopeSvg(envelopeId);
  String get frontLayerSvg => LetterAppearance.frontLayerSvg(envelopeId);
  String get paperSvg => LetterAppearance.paperSvg(paperId);
  String get sealSvg => LetterAppearance.sealSvg(sealId);
}
