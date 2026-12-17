import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/glass_surface.dart';
import 'package:lome/widgets/liquid_press.dart';

Widget _wrap(Widget child) =>
    MaterialApp(home: Scaffold(body: Center(child: child)));

GlassSurface _glass(WidgetTester tester) =>
    tester.widget<GlassSurface>(find.byType(GlassSurface));

double? _veil(WidgetTester tester) => _glass(tester).veilOpacity;

double _tintAlpha(WidgetTester tester) => _glass(tester).tint!.a;

Matrix4 _pressTransform(WidgetTester tester) =>
    tester
        .widget<Transform>(
          find.descendant(
            of: find.byType(LiquidPress),
            matching: find.byType(Transform),
          ),
        )
        .transform;

void main() {
  testWidgets('AppButton：玻璃按钮按压变通透，松手回弹并触发 onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(AppButton(label: '按我', onPressed: () => taps++)),
    );

    // 生成树里带 MD 水波纹（InkWell），点击语义由它承担。
    expect(find.byType(InkWell), findsOneWidget);
    expect(_veil(tester), closeTo(0.28, 0.001));
    expect(_tintAlpha(tester), closeTo(0.85, 0.001));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppButton)),
    );
    await tester.pump();

    // 按住：霜层与婴儿蓝都变通透。
    expect(_veil(tester), lessThan(0.28));
    expect(_tintAlpha(tester), lessThan(0.85));
    expect(taps, 0);

    await gesture.up();
    await tester.pumpAndSettle();

    expect(_veil(tester), closeTo(0.28, 0.001));
    expect(_tintAlpha(tester), closeTo(0.85, 0.001));
    expect(taps, 1);
  });

  testWidgets('AppButton：禁用时不响应按压，也不触发 onPressed', (tester) async {
    await tester.pumpWidget(_wrap(const AppButton(label: '禁用')));
    await tester.pumpAndSettle();

    final opacity = tester.widget<AnimatedOpacity>(
      find.byType(AnimatedOpacity),
    );
    expect(opacity.opacity, 0.5);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppButton)),
    );
    await tester.pump();
    expect(_veil(tester), closeTo(0.28, 0.001));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(InkWell), findsOneWidget);
  });

  testWidgets('AppButton：按住拖拽跟手形变，松手果冻回弹归位', (tester) async {
    await tester.pumpWidget(_wrap(AppButton(label: '拖我', onPressed: () {})));
    expect(_pressTransform(tester), Matrix4.identity());

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppButton)),
    );
    await tester.pump();
    await gesture.moveBy(const Offset(14, 6));
    await tester.pump();

    // 跟手位移 + 纵向压扁 + 微倾斜，形变只走 transform 不改布局。
    final dragged = _pressTransform(tester);
    expect(dragged.entry(0, 3), greaterThan(0));
    expect(dragged.entry(1, 1), lessThan(0.95));
    expect(dragged.entry(1, 0), isNot(0));
    expect(tester.getSize(find.byType(AppButton)).height, 64);

    await gesture.up();
    await tester.pumpAndSettle();
    expect(_pressTransform(tester), Matrix4.identity());
  });

  testWidgets('AppButton：bottomNavigationBar 等有界松约束下保持固定高度', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          bottomNavigationBar: AppButton(
            label: '发布留言',
            size: AppButtonSize.medium,
            expand: true,
            onPressed: () {},
          ),
        ),
      ),
    );

    // 回归：GlassSurface 内部的 Center 曾在有界松约束下撑满整屏，
    // 导致留言编辑页底栏按钮盖住正文。
    expect(tester.getSize(find.byType(AppButton)).height, 44);
  });
}
