import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../utils/letter_appearance.dart';

/// 按信件外观渲染队友新素材的「合上信封」。
///
/// 列表页 / 信封预览 / 首页来信卡片共用同一套封口贴尺寸与位置，
/// 与开信页 Rive 画板（16 画板 `<主题>-<封口贴>`）的视觉比例保持一致：
/// 封口贴放大并居中偏下、不再绘制邮票占位底图。
class LetterEnvelopeArt extends StatelessWidget {
  const LetterEnvelopeArt({
    super.key,
    required this.style,
    this.borderRadius = 18,
    this.shadowColor,
    this.showSeal = true,
    this.recipientLabel,
    this.tipText,
    this.tipStyle,
    this.attachmentThumb,
  });

  final LetterStyle style;
  final double borderRadius;
  final Color? shadowColor;
  final bool showSeal;
  final String? recipientLabel;
  final String? tipText;
  final TextStyle? tipStyle;
  final Widget? attachmentThumb;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          if (shadowColor != null)
            BoxShadow(
              color: shadowColor!,
              blurRadius: 16,
              offset: const Offset(0, 8),
            ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          fit: StackFit.expand,
          children: [
            SvgPicture.asset(
              style.closedEnvelopeSvg,
              fit: BoxFit.fill,
              placeholderBuilder: (_) => const ColoredBox(color: Colors.white),
            ),
            // 仅在信件确实带图片附件时显示缩略图；不再有邮票占位底图。
            if (attachmentThumb != null)
              Positioned(right: 10, top: 10, child: attachmentThumb!),
            if (showSeal)
              Align(
                alignment: const Alignment(0, 0.24),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final sealSize = constraints.maxWidth * 0.26;
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          width: sealSize,
                          height: sealSize,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              LetterSealArt(style: style),
                              if (recipientLabel != null)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'to ($recipientLabel)',
                                      maxLines: 1,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xFF82766F),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (tipText != null) ...[
                          const SizedBox(height: 6),
                          Text(tipText!, maxLines: 1, style: tipStyle),
                        ],
                      ],
                    );
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 队友新素材的封口贴。
class LetterSealArt extends StatelessWidget {
  const LetterSealArt({super.key, required this.style});

  final LetterStyle style;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      style.sealSvg,
      fit: BoxFit.contain,
      placeholderBuilder: (_) => const SizedBox.shrink(),
    );
  }
}
