part of 'hearth.dart';

// Design units match the 680 x 1491 home composition.
class _Light {
  final Canvas c;
  final double t, level, lastPet, start;
  final Friend? tapped;
  final _Beat motion;
  _Light(
    this.c,
    this.t,
    this.level,
    this.lastPet,
    this.start,
    this.tapped,
    this.motion,
  );

  static const page = Rect.fromLTWH(0, 0, 680, 1492);
  static const snowTop = Rect.fromLTRB(-140, 881.15, 782.3, 1421.9);
  static const over = BlendMode.srcOver;
  static const inside = BlendMode.srcATop;
  double pulse(double x, double center, double width) =>
      math.exp(-math.pow((x - center) / width, 2));
  double get warmth =>
      level *
      (1 - .24 * motion.bend) *
      (.86 +
          .045 * math.sin(2 * math.pi * t / 1.6) +
          .026 * math.sin(5 * math.pi * t) +
          .18 * pulse(t - lastPet, .21, .18) +
          .28 * pulse(t - start, .20, .15));
  Paint solid(int value, double alpha) =>
      Paint()..color = Color(value).withValues(alpha: alpha.clamp(0.0, 1.0));
  void gradient(
    Rect rect,
    Offset from,
    Offset to,
    List<int> colors,
    List<double> stops, {
    BlendMode mode = over,
  }) {
    c.drawRect(
      rect,
      Paint()
        ..blendMode = mode
        ..shader = Gradient.linear(
          from,
          to,
          colors.map(Color.new).toList(),
          stops,
        ),
    );
  }

  void pool(
    double x,
    double y,
    double w,
    double h,
    int color,
    double strength, {
    double angle = 0,
    BlendMode mode = over,
    double core = .25,
  }) {
    c.save();
    c.translate(x, y);
    c.rotate(angle);
    c.scale(1, h / w);
    final col = Color(color);
    final fill =
        Paint()
          ..blendMode = mode
          ..shader = Gradient.radial(
            Offset.zero,
            w,
            [
              col.withValues(alpha: strength.clamp(0.0, 1.0)),
              col.withValues(alpha: (strength * .78).clamp(0.0, 1.0)),
              col.withValues(alpha: (strength * .31).clamp(0.0, 1.0)),
              col.withValues(alpha: 0),
            ],
            [0, core, .66, 1],
          );
    c.drawCircle(Offset.zero, w, fill);
    c.restore();
  }

  void oval(
    double x,
    double y,
    double w,
    double h,
    int color,
    double strength, {
    double angle = 0,
  }) {
    c.save();
    c.translate(x, y);
    c.rotate(angle);
    c.drawOval(
      Rect.fromCenter(center: Offset.zero, width: w, height: h),
      solid(color, strength),
    );
    c.restore();
  }

  void ice(double x, double y, double size, double intensity, int color) {
    final p =
        Path()
          ..moveTo(0, -size)
          ..quadraticBezierTo(.045 * size, -.08 * size, size * .72, 0)
          ..quadraticBezierTo(.045 * size, .08 * size, 0, size)
          ..quadraticBezierTo(-.045 * size, .08 * size, -size * .72, 0)
          ..quadraticBezierTo(-.045 * size, -.08 * size, 0, -size);
    c.save();
    c.translate(x, y);
    c.drawPath(p, solid(color, intensity));
    c.restore();
  }

  void sky(Picture star) {
    gradient(
      page,
      Offset.zero,
      const Offset(0, 960),
      [0xff070936, 0xff131a50, 0xff273a78, 0xff627fba, 0xff9eafda],
      [0, .32, .63, .91, 1],
    );
    pool(325, 770, 474, 560, 0xff7564b2, .23);
    pool(512, 840, 340, 285, 0xffafc5f6, .18);
    final r = math.Random(12);
    for (int i = 0; i < 50; i++) {
      final x = r.nextDouble() * 680, y = 80 + r.nextDouble() * 660;
      final a = .23 + .12 * math.sin(t * .82 + i * .81) + r.nextDouble() * .19;
      final size = r.nextDouble() * 1.32 + .58;
      if (i % 13 == 2) {
        ice(x, y, 5 + size * 1.5, a + .22, 0xffd0efff);
      } else {
        c.drawCircle(Offset(x, y), size, solid(0xffcae5ff, a));
      }
    }
    shootingStar();
    // The distant slope passes behind both the pines and the nearer ridge.
    final rear =
        Path()
          ..moveTo(0, 711)
          ..cubicTo(181, 688, 229, 757, 380, 737)
          ..cubicTo(497, 722, 566, 675, 680, 693)
          ..lineTo(680, 970)
          ..lineTo(0, 970)
          ..close();
    c.drawPath(
      rear,
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, 692),
          const Offset(0, 940),
          const [Color(0x196c95ce), Color(0xb04971a4)],
        ),
    );
    for (final s in [
      const Offset(572, 246),
      const Offset(328, 290),
      const Offset(528, 444),
    ]) {
      final v = .74 + .21 * math.sin(t * 1.47 + s.dy);
      pool(s.dx, s.dy, 53, 53, 0xffffca66, .16 * v);
      pool(s.dx, s.dy, 24, 24, 0xffffdf5a, .24 * v);
      c.save();
      c.translate(s.dx, s.dy);
      c.scale(.42 + .07 * v);
      c.rotate(.055 * math.sin(t * .82 + s.dx));
      c.translate(-27, -23.5);
      c.saveLayer(
        const Rect.fromLTWH(-1, -1, 56, 49),
        Paint()
          ..colorFilter = const ColorFilter.mode(
            Color(0xffffdf7c),
            BlendMode.srcIn,
          ),
      );
      c.drawPicture(star);
      c.restore();
      c.restore();
    }
  }

  void land(_Layer terrain) {
    c.saveLayer(page, Paint());
    terrain.draw(c, 0, 0, 1);
    // A single ambient treatment reaches the snow caps, trunks and island.
    gradient(
      page,
      const Offset(0, 340),
      const Offset(0, 1492),
      [
        0x14173466,
        0x2822407b,
        0x4928437c,
        0x851d376a,
        0x4e678bc5,
        0x541b438e,
        0x912c396a,
      ],
      [0, .15, .32, .46, .55, .89, 1],
      mode: inside,
    );
    pool(52, 849, 230, 348, 0xff124d62, .25, mode: inside);
    pool(76, 655, 139, 100, 0xffcfe6ff, .19, mode: inside);
    pool(581, 649, 309, 314, 0xff759ad1, .18, mode: inside);
    c.restore();
  }

  void snow() {
    c.save();
    var surface = Path()..addOval(snowTop);
    // Keep the ambient snow colour off the foreground tree trunks.
    for (final base in [const Offset(46, 934), const Offset(150, 911)]) {
      final trunk =
          Path()
            ..moveTo(-22, -60)
            ..lineTo(-2, -60)
            ..lineTo(10, -2)
            ..arcToPoint(
              const Offset(-10, 2),
              radius: const Radius.circular(10.3),
            );
      surface = Path.combine(
        PathOperation.difference,
        surface,
        trunk.shift(base),
      );
    }
    c.clipPath(surface);
    gradient(
      snowTop,
      const Offset(300, 877),
      const Offset(340, 1422),
      [0x33c0dcff, 0x639fb8ec, 0x763e69b5, 0x5e415e99],
      [0, .35, .8, 1],
    );
    pool(311, 1030, 509, 271, 0xffc2dcff, .58);
    pool(32, 928, 268, 143, 0xff3566a0, .35, angle: -.2);
    pool(671, 1039, 199, 144, 0xff5c79c3, .27, angle: .42);
    final drift =
        Path()
          ..moveTo(-10, 1160)
          ..cubicTo(245, 1105, 319, 1352, 734, 1171)
          ..lineTo(720, 1494)
          ..lineTo(-10, 1494)
          ..close();
    c.drawPath(
      drift,
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, 1155),
          const Offset(0, 1380),
          const [Color(0x4dd6eaff), Color(0x085d7fc7)],
        ),
    );
    pool(341, 1090, 380, 226, 0xffffbb87, .62 * warmth, core: .33);
    pool(340 + motion.bend * 52, 1062, 278, 160, 0xffffe2b2, .73 * warmth);
    pool(340 + motion.bend * 21, 1096, 209, 101, 0xffffab5d, .56 * warmth);
    pool(345, 1104, 145, 76, 0xffffd778, .81 * warmth);
    for (final root in [const Offset(46, 939), const Offset(149, 917)]) {
      pool(root.dx - 6, root.dy + 6, 45, 11, 0xff425793, .43, angle: -.18);
      oval(root.dx + 4, root.dy + 6, 36, 7, 0xffcfe6ff, .5, angle: -.14);
    }
    tracks();
    c.restore();
  }

  void tracks() {
    // The paths spread as they get closer to the viewer.
    void printAt(
      double x,
      double y,
      double w,
      double h,
      double a,
      double opacity,
    ) {
      oval(x - 1, y + 2.5, w + 2, h, 0xffecf7ff, .43 * opacity, angle: a);
      oval(x, y, w, h, 0xff4a77b4, .31 * opacity, angle: a);
      pool(x, y - 1, w * .51, h * .48, 0xff54648d, .22 * opacity, angle: a);
    }

    var n = 0;
    for (final point in [
      const Offset(7, 1214),
      const Offset(29, 1174),
      const Offset(81, 1168),
      const Offset(96, 1125),
      const Offset(142, 1117),
      const Offset(141, 1085),
    ]) {
      final scale = 1.0 - n * .055;
      for (int j = -1; j <= 1; j++) {
        printAt(
          point.dx + j * 8 * scale,
          point.dy + (j == 0 ? -4 : 0),
          8 * scale,
          13 * scale,
          -.42 + j * .42,
          1 - n * .095,
        );
      }
      n++;
    }
    for (final step in [
      (648.0, 1150.0, 32.0, .3),
      (627.0, 1109.0, 30.0, .62),
      (583.0, 1104.0, 26.0, .23),
      (564.0, 1070.0, 25.0, .51),
      (531.0, 1064.0, 23.0, .23),
    ]) {
      printAt(step.$1, step.$2, step.$3, step.$3 * .37, step.$4, .65);
    }
    final r = math.Random(51);
    for (int j = 0; j < 78; j++) {
      final x = r.nextDouble() * 680, y = 957 + r.nextDouble() * 445;
      final opacity = .11 + r.nextDouble() * .36;
      final radius = .9 + r.nextDouble() * 1.7;
      oval(
        x,
        y,
        radius * 2.3,
        radius,
        0xfff0f9ff,
        opacity,
        angle: r.nextDouble() - .5,
      );
    }
    for (final p in [
      const Offset(99, 1003),
      const Offset(43, 1122),
      const Offset(189, 1180),
      const Offset(372, 1268),
      const Offset(568, 1199),
      const Offset(590, 981),
      const Offset(75, 1294),
    ]) {
      final value =
          math.pow(.5 + .5 * math.sin(t * 1.73 + p.dx * 2), 5).toDouble();
      ice(p.dx, p.dy, 3.2 + 4 * value, .16 + .66 * value, 0xfff9fbff);
    }
  }

  // Reuse the moving silhouette itself, so the rim follows each flipper.
  void rim(
    Picture figure,
    Rect box,
    Offset away,
    int tone,
    double intensity,
    double softness,
  ) {
    if (intensity < .005) return;
    c.saveLayer(box, Paint()..blendMode = inside);
    c.drawRect(box, solid(tone, intensity));
    c.saveLayer(
      box,
      Paint()
        ..blendMode = BlendMode.dstOut
        ..imageFilter = ImageFilter.blur(sigmaX: softness, sigmaY: softness),
    );
    c.translate(away.dx, away.dy);
    c.drawPicture(figure);
    c.restore();
    c.restore();
  }

  void company(Map<Friend, _Layer> cast) {
    for (final f in Friend.values) {
      final isLeft = f == Friend.chick, air = f == Friend.tangyuan;
      final x =
          air
              ? 340.0 + motion.drift
              : isLeft
              ? 198.0
              : 481.0;
      final floor =
          air
              ? 925.0
              : isLeft
              ? 1056.0
              : 1032.0;
      final lift = air ? motion.height : 0.0;
      final y = air ? 807 + lift : floor;
      final side =
          air
              ? 0.0
              : isLeft
              ? 1.0
              : -1.0;
      final p = tapped == f ? pulse(t - lastPet, .27, .22) : 0.0;
      if (air) {
        pool(x, floor, 60 - lift * .28, 11.5, 0xff445d99, .20 + .002 * lift);
      } else {
        // Cast away from the fire. Contact stays on the snow when a friend hops.
        pool(
          x - 65 * side,
          floor - 21,
          140,
          25,
          0xff394a83,
          .28 * warmth,
          angle: side * .31,
        );
        pool(
          x + 4 * side,
          floor + (isLeft ? 6 : 0),
          82,
          16,
          0xff4b4e83,
          .34 - .07 * p,
        );
        for (final sign in [-1, 1]) {
          pool(
            x + sign * 25 + 4 * side,
            floor + (isLeft ? 8 : sign * -1),
            isLeft ? 17 : 33,
            isLeft ? 5.5 : 7,
            0xff323260,
            .57 - .2 * p,
          );
        }
      }
      c.save();
      c.translate(x, y);
      if (air) {
        c.rotate(motion.sway);
        c.scale(1 + .67 * motion.squash, 1 - motion.squash);
      } else {
        final stutter = motion.tremble(f);
        final push = motion.strength(motion.wind + (isLeft ? .19 : -.20));
        final pressure = math.max(motion.cold, .76 * push);
        final lean =
            side *
                (.062 +
                    .016 * math.sin(t * 1.74 + side) -
                    .034 * p +
                    .073 * pressure -
                    .026 * motion.launch) +
            push * .073 +
            .036 * stutter;
        // Tuck the shoulders and tilt from the soles. Do not shake the ground.
        c.rotate(lean);
        c.scale(
          1 + .053 * pressure - .015 * stutter,
          1 - .101 * pressure + .022 * stutter + .037 * motion.launch,
        );
      }
      final box =
          air
              ? const Rect.fromLTWH(-100, -125, 200, 215)
              : const Rect.fromLTWH(-145, -262, 290, 322);
      final recorder = PictureRecorder();
      final local = Canvas(recorder, box);
      if (isLeft) {
        cast[f]!.draw(local, -113, -200, .60);
      } else if (air) {
        cast[f]!.draw(local, -72, -48, .75);
        cheeks(local);
      } else {
        cast[f]!.draw(local, -127, -211, .44);
      }
      if (!air) foldedArms(local, f);
      final figure = recorder.endRecording();
      c.saveLayer(box, Paint());
      c.drawPicture(figure);
      if (air) {
        gradient(
          box,
          const Offset(0, -42),
          const Offset(0, 41),
          [0x021a4e91, 0x0b567ac7, 0x71315ab1],
          [0, .45, 1],
          mode: inside,
        );
        pool(-3, 37, 67, 48, 0xffffae54, .56 * warmth, mode: inside);
      } else {
        gradient(
          box,
          Offset(side * 18, -170),
          Offset(-side * 60, -15),
          [0x033e5789, 0x13436db8, 0x6d445490],
          [0, .55, 1],
          mode: inside,
        );
        if (!isLeft) {
          pool(67, -66, 62, 78, 0xff5575ac, .29, mode: inside);
        }
        pool(
          side * 69,
          -31,
          129,
          146,
          0xffff9843,
          .63 * warmth,
          mode: inside,
          core: .18,
        );
        pool(side * 57, -87, 60, 103, 0xffffd47a, .30 * warmth, mode: inside);
      }
      rim(figure, box, Offset(3 * side, 3), 0xffbee1ff, .34, 2);
      rim(figure, box, Offset(-5 * side, -3), 0xffffde8b, .55 * warmth, 2.8);
      c.restore();
      figure.dispose();
      c.restore();
      breath(f);
    }
  }

  void hearth(_Layer fire) {
    pool(338, 1117, 134, 28, 0xff57436c, .36);
    pool(341, 1118, 91, 14, 0xff412f42, .58);
    for (final s in [-1, 1]) {
      pool(341 + s * 65, 1124, 25, 7, 0xff553549, .62);
      pool(341 + s * 78, 1104, 26, 8, 0xff855840, .41);
    }
    pool(340 + motion.bend * 51, 1055, 192, 178, 0xffff994c, .19 * warmth);
    const box = Rect.fromLTWH(202, 864, 284, 300);
    c.saveLayer(box, Paint());
    fire.draw(c, 214, 894, .53);
    pool(
      343 + motion.bend * 38,
      1048 + motion.bend * 15,
      61,
      60,
      0xffffeb84,
      .91 * warmth,
      mode: inside,
    );
    pool(341, 1085, 77, 8, 0xffffd172, .28 * warmth, mode: inside);
    c.restore();
  }
}
