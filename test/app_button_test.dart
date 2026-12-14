import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lome/widgets/app_button.dart';
import 'package:lome/widgets/glass_surface.dart';

Widget _wrap(Widget child) =>
    MaterialApp(home: Scaffold(body: Center(child: child)));

double? _veil(WidgetTester tester) =>
    tester.widget<GlassSurface>(find.byType(GlassSurface)).veilOpacity;

void main() {
  testWidgets('AppButton：玻璃按钮按压变通透，松手回弹并触发 onPressed', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      _wrap(AppButton(label: '按我', onPressed: () => taps++)),
    );

    // 生成树里带 MD 水波纹（InkWell），点击语义由它承担。
    expect(find.byType(InkWell), findsOneWidget);
    expect(_veil(tester), closeTo(0.13, 0.001));

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(AppButton)),
    );
    await tester.pump();

    // 按住：霜层与鼠尾草色都变通透。
    expect(_veil(tester), lessThan(0.13));
    expect(taps, 0);

    await gesture.up();
    await tester.pumpAndSettle();

    expect(_veil(tester), closeTo(0.13, 0.001));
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
    expect(_veil(tester), closeTo(0.13, 0.001));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(find.byType(InkWell), findsOneWidget);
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
