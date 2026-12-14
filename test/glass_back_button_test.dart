import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lome/styles/app_colors.dart';
import 'package:lome/widgets/glass_back_button.dart';
import 'package:lome/widgets/glass_surface.dart';

Widget _wrap(VoidCallback onTap, {bool disableAnimations = false}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(body: Center(child: GlassBackButton(onTap: onTap))),
    ),
  );
}

GlassSurface _surface(WidgetTester tester) =>
    tester.widget<GlassSurface>(find.byType(GlassSurface));

Transform _transform(WidgetTester tester) => tester.widget<Transform>(
  find
      .descendant(
        of: find.byType(GlassBackButton),
        matching: find.byType(Transform),
      )
      .first,
);

Icon _icon(WidgetTester tester) =>
    tester.widget<Icon>(find.byIcon(Icons.arrow_back_ios_new));

void main() {
  testWidgets('按下即时变通透、箭头闪白、轻微压扁；松手弹簧归位并触发 onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(() => taps++));

    // 静止：玻璃霜层 0.09，箭头用主题深色。
    expect(_surface(tester).veilOpacity, closeTo(0.09, 0.001));
    expect(_icon(tester).color, AppColors.textSecondary);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(GlassBackButton)),
    );
    await tester.pump();

    // 按住：玻璃更通透、箭头向白色偏移、整体压扁。
    expect(_surface(tester).veilOpacity, closeTo(0.015, 0.001));
    expect(_icon(tester).color, isNot(AppColors.textSecondary));
    expect(_transform(tester).transform.entry(1, 1), lessThan(0.95));
    expect(taps, 0);

    await gesture.up();
    await tester.pumpAndSettle();

    // 松手：完全归位，onTap 只触发一次。
    expect(_surface(tester).veilOpacity, closeTo(0.09, 0.001));
    expect(_icon(tester).color, AppColors.textSecondary);
    expect(_transform(tester).transform.entry(1, 1), closeTo(1, 0.001));
    expect(taps, 1);
  });

  testWidgets('按住拖拽：跟手位移 + 倾斜，限幅 ±10px', (tester) async {
    await tester.pumpWidget(_wrap(() {}));
    final center = tester.getCenter(find.byType(GlassBackButton));

    final gesture = await tester.startGesture(center);
    await tester.pump();

    await gesture.moveBy(const Offset(8, 0));
    await tester.pump();

    final m = _transform(tester).transform;
    // 向右拖：向正方向平移且产生顺时针倾斜（sin > 0）。
    expect(m.entry(0, 3), greaterThan(0.5));
    expect(m.entry(1, 0), greaterThan(0));
    // 拉伸超出限幅的部分被夹住：位移不超过 10 * 0.24。
    expect(m.entry(0, 3), lessThanOrEqualTo(10 * 0.24 + 0.001));

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('系统「移除动画」时松手直接归位，不做回弹', (tester) async {
    var taps = 0;
    await tester.pumpWidget(_wrap(() => taps++, disableAnimations: true));
    final center = tester.getCenter(find.byType(GlassBackButton));

    final gesture = await tester.startGesture(center);
    await tester.pump();
    await gesture.moveBy(const Offset(60, 0));
    await tester.pump();

    // 松手后必须一帧归位，不跑弹簧。
    await gesture.up();
    await tester.pump();

    expect(_surface(tester).veilOpacity, closeTo(0.09, 0.001));
    expect(_transform(tester).transform.entry(1, 1), closeTo(1, 0.001));

    await tester.pumpAndSettle();
    expect(taps, 0, reason: '拖动超过 slop 后不应触发返回');
  });
}
