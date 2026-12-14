import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lome/widgets/pressable_scale.dart';

void main() {
  double scaleOf(WidgetTester tester) {
    final transform = tester.widget<Transform>(
      find
          .descendant(
            of: find.byType(PressableScale),
            matching: find.byType(Transform),
          )
          .first,
    );
    return transform.transform.entry(0, 0);
  }

  Widget wrap(Widget child, {bool disableAnimations = false}) {
    return MaterialApp(
      home: Builder(
        builder:
            (context) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(disableAnimations: disableAnimations),
              child: Scaffold(body: Center(child: child)),
            ),
      ),
    );
  }

  testWidgets('按下即时缩小，松手弹簧回弹并触发 onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      wrap(
        PressableScale(
          pressedScale: 0.96,
          onTap: () => taps++,
          child: const SizedBox(width: 120, height: 48),
        ),
      ),
    );

    expect(scaleOf(tester), 1.0);

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PressableScale)),
    );
    await tester.pump();
    expect(scaleOf(tester), closeTo(0.96, 0.001));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(scaleOf(tester), closeTo(1.0, 0.001));
    expect(taps, 1);
  });

  testWidgets('滑出触控阈值即回弹，且不触发 onTap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      wrap(
        PressableScale(
          pressedScale: 0.96,
          onTap: () => taps++,
          child: const SizedBox(width: 120, height: 48),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PressableScale)),
    );
    await tester.pump();
    expect(scaleOf(tester), closeTo(0.96, 0.001));

    await gesture.moveBy(const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(scaleOf(tester), closeTo(1.0, 0.001));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(taps, 0);
  });

  testWidgets('禁用（onTap 为空）时无按压缩放', (tester) async {
    await tester.pumpWidget(
      wrap(
        const PressableScale(
          pressedScale: 0.96,
          child: SizedBox(width: 120, height: 48),
        ),
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PressableScale)),
    );
    await tester.pump();
    expect(scaleOf(tester), 1.0);

    await gesture.up();
    await tester.pumpAndSettle();
  });

  testWidgets('系统移除动画时松手直接归位', (tester) async {
    await tester.pumpWidget(
      wrap(
        PressableScale(
          pressedScale: 0.96,
          onTap: () {},
          child: const SizedBox(width: 120, height: 48),
        ),
        disableAnimations: true,
      ),
    );

    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PressableScale)),
    );
    await tester.pump();
    expect(scaleOf(tester), closeTo(0.96, 0.001));

    await gesture.up();
    await tester.pump();
    expect(scaleOf(tester), 1.0);
  });
}
