part of 'hearth.dart';

extension _Drift on _Light {
  void shootingStar() {
    final p = motion.starProgress;
    if (p < 0 || p > 1 || !motion.lit) return;
    final glow = _hold(p, 0, .14, .74, 1);
    final tip = Offset(85 + p * 474, 197 + p * 140 + p * p * 77);
    final tail = Offset(174, 54 + 49 * p);
    final ray =
        Path()
          ..moveTo(tip.dx, tip.dy - 2.25)
          ..lineTo(tip.dx - tail.dx, tip.dy - tail.dy)
          ..lineTo(tip.dx, tip.dy + 2.25)
          ..close();
    c.drawPath(
      ray,
      Paint()
        ..shader = Gradient.linear(tip - tail, tip, [
          const Color(0x0070a4ff),
          const Color(0xfffff5cc).withValues(alpha: .91 * glow),
        ]),
    );
    pool(tip.dx, tip.dy, 24, 24, 0xfffcdf9a, .45 * glow);
    ice(tip.dx, tip.dy, 10, glow, 0xfffffbde);
    for (int i = 1; i < 8; i++) {
      final at = tip - tail * (i / 8.5) + Offset(0, 6 * math.sin(i * 5.3) + 6);
      c.drawCircle(at, 1.35, solid(0xffdeefff, .51 * glow * (1 - i / 8.5)));
    }
  }

  void cheeks(Canvas local) {
    for (final sign in [-1, 1]) {
      final at = Offset(
        motion.look * .64 + sign * 16,
        motion.watch * .61 + 2 + sign * .72,
      );
      final rose = motion.joy;
      local.drawOval(
        Rect.fromCenter(center: at, width: 9 + 3 * rose, height: 5.4 + rose),
        Paint()
          ..shader = Gradient.radial(at, 6, [
            const Color(0xffffaaa2).withValues(alpha: .43 + .31 * rose),
            const Color(0x00ffbcb0),
          ]),
      );
    }
    final fear = motion.cold * (1 - .81 * motion.alarm);
    if (fear > .01) {
      final center = Offset(
        .7 + motion.look * .62,
        7.05 + motion.watch * .63 + motion.tremble(Friend.tangyuan),
      );
      final k = (1.78 + motion.tremble(Friend.tangyuan) * 1.18) * fear;
      final lip =
          Path()
            ..moveTo(-5.4, 0)
            ..quadraticBezierTo(-3.6, -k * 1.48, -1.8, 0)
            ..quadraticBezierTo(0, k * 1.48, 1.8, 0)
            ..quadraticBezierTo(3.6, -k * 1.48, 5.4, 0);
      local.drawPath(
        lip.shift(center),
        Paint()
          ..style = PaintingStyle.stroke
          ..color =
              Color.lerp(
                const Color(0xfff8bbcf),
                const Color(0xff798bb1),
                fear,
              )!
          ..strokeWidth = 1.9 * fear
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  // The drawn wings sit behind the chest when folded. Turn the near side
  // of each wing over the chest, with a narrow cast shadow at the wrist.
  void foldedArms(Canvas local, Friend f) {
    final bird = f == Friend.chick;
    final tuck = math.max(motion.cold, .83 * motion.huddle);
    if (tuck < .21) return;
    final flutter = motion.tremble(f, lag: .04);
    for (final sign in [1, -1]) {
      final q = _ease(tuck, .17 + (sign + 1) * .038, .98);
      final a = _ease(q, .02, .48);
      if (a < .001) continue;
      local.save();
      local.scale(sign.toDouble(), 1);
      local.translate(
        bird ? 32 : 35,
        (bird ? -56.0 : -72.0) - 1.5 * flutter + sign * 1.6,
      );
      local.rotate(-.07 + q * (bird ? 1.04 : .98) + sign * .057 * flutter);
      local.scale(bird ? .90 : 1.08, (bird ? .91 : 1.06) * (.64 + .36 * q));
      final wing =
          Path()
            ..moveTo(-5, -4)
            ..cubicTo(-10, 3, -9, 27, -6, 35)
            ..cubicTo(-4, 42, 4, 43, 8, 37)
            ..cubicTo(14, 25, 11, 6, 5, -1)
            ..quadraticBezierTo(1, -5, -5, -4)
            ..close();
      local.drawPath(
        wing.shift(const Offset(3, 1.2)),
        Paint()
          ..color = Color(
            bird ? 0xff754937 : 0xff48578b,
          ).withValues(alpha: .27 * a)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.8),
      );
      final bright = Color(bird ? 0xffffef9b : 0xfffdfdff);
      final shade = Color(bird ? 0xffedbf65 : 0xffc4d5f3);
      local.drawPath(
        wing,
        Paint()
          ..shader = Gradient.linear(
            const Offset(-7, 10),
            const Offset(14, 15),
            [bright.withValues(alpha: a), shade.withValues(alpha: a)],
          ),
      );
      local.restore();
    }
  }

  // A short, tapered trace, following the gust rather than filling the sky.
  void streak(
    Path curve,
    double start,
    double duration,
    double length,
    double width,
    double opacity,
  ) {
    final v = (motion.wind - start) / duration;
    if (v <= 0 || v >= 1) return;
    final route = curve.computeMetrics().first;
    final tip =
        route.length * (v + .037 * math.sin(2 * math.pi * v)) * (1 + length);
    final show = _hold(v, 0, .17, .82, 1);
    final trail = Path();
    final edge = <Offset>[];
    for (int j = 0; j <= 62; j++) {
      final f = j / 62.0;
      final d = tip - route.length * length * (1 - f);
      if (d < 0 || d > route.length) continue;
      final tan = route.getTangentForOffset(d)!;
      final w = width * math.sin(f * math.pi) * (.37 + .65 * f);
      final cross = Offset(tan.vector.dy, -tan.vector.dx) * w;
      final p = tan.position + cross;
      if (edge.isEmpty) {
        trail.moveTo(p.dx, p.dy);
      } else {
        trail.lineTo(p.dx, p.dy);
      }
      edge.add(tan.position - cross);
    }
    if (edge.length < 2) return;
    for (final p in edge.reversed) {
      trail.lineTo(p.dx, p.dy);
    }
    c.drawPath(trail..close(), solid(0xfff3fcff, opacity * show));
  }

  void breeze() {
    final s = motion.wind;
    if (s < 0 || s > 4.2) return;
    pool(138, 667, 544, 367, 0xffb5edff, .081 * motion.snowBlow);
    final high =
        Path()
          ..moveTo(-114, 556)
          ..cubicTo(54, 554, 155, 495, 263, 537)
          ..cubicTo(375, 580, 387, 459, 316, 472)
          ..cubicTo(249, 482, 292, 602, 479, 538)
          ..cubicTo(614, 491, 688, 520, 816, 470);
    streak(high, .015, 1.54, .29, 2.6, .53);
    streak(
      Path()
        ..moveTo(-112, 576)
        ..cubicTo(76, 573, 173, 509, 278, 569)
        ..cubicTo(455, 671, 604, 476, 846, 513),
      .16,
      1.40,
      .16,
      1.8,
      .36,
    );
    final low =
        Path()
          ..moveTo(-119, 740)
          ..cubicTo(44, 726, 103, 677, 275, 713)
          ..cubicTo(424, 744, 449, 612, 368, 637)
          ..cubicTo(309, 655, 396, 749, 550, 683)
          ..cubicTo(630, 647, 740, 625, 837, 670);
    streak(low, .79, 1.39, .32, 3.3, .55);
    streak(
      Path()
        ..moveTo(-92, 757)
        ..cubicTo(174, 690, 218, 776, 421, 723)
        ..quadraticBezierTo(724, 646, 836, 686),
      .86,
      1.34,
      .24,
      1.9,
      .41,
    );
    streak(
      Path()
        ..moveTo(-114, 969)
        ..cubicTo(79, 875, 178, 1043, 365, 1011)
        ..cubicTo(473, 993, 542, 932, 826, 881),
      1.08,
      1.41,
      .36,
      3.3,
      .69,
    );
    streak(
      Path()
        ..moveTo(-110, 1073)
        ..cubicTo(43, 1033, 330, 1160, 537, 1020)
        ..cubicTo(609, 973, 704, 1000, 811, 1002),
      1.32,
      1.18,
      .27,
      2.1,
      .57,
    );
    powder(false, .39, 8);
    powder(true, 1.18, 15);
    powder(false, 1.67, 9);
    sparks(s - 1.48, 15);
  }

  void powder(bool near, double start, int count) {
    final s = motion.wind - start;
    if (s < 0 || s > 2.12) return;
    final r = math.Random((start * 100).round());
    final anchor = near ? const Offset(116, 619) : const Offset(23, 558);
    final tip = anchor + Offset(near ? 23 : 12, -3);
    for (int i = 0; i < count; i++) {
      final p = (s - .14 * r.nextDouble()) / (.78 + r.nextDouble() * 1.14);
      final vx = 130 + r.nextDouble() * 285;
      final rise = 15 + 53 * r.nextDouble(), fall = 69 + r.nextDouble() * 158;
      final radius = 1.5 + 3.4 * r.nextDouble();
      if (p <= 0 || p >= 1) continue;
      final x = tip.dx + vx * (1.25 * p - .25 * p * p);
      final y = tip.dy + fall * p * p - rise * p;
      final opacity = _hold(p, 0, .09, .46, 1);
      if (i % 5 == 0) {
        pool(x, y, 14 + 18 * p, 7 + 7 * p, 0xffe9faff, .25 * opacity);
      }
      oval(
        x,
        y,
        radius * 2.05,
        radius * 1.61,
        0xfff7fcff,
        opacity * .84,
        angle: .35 * p,
      );
    }
  }

  void breath(Friend who) {
    if (motion.cold < .02) return;
    // Emission points in snow-island coordinates. Once exhaled, each
    // cloud continues to rise without inheriting a shiver or the next jump.
    final (mouth, sign, delay) = switch (who) {
      Friend.chick => (const Offset(214, 961), 1.0, 2.21),
      Friend.seal => (const Offset(461, 925), -1.0, 2.67),
      Friend.tangyuan => (const Offset(343, 834), 1.0, 3.29),
    };
    for (int k = 0; k < 2; k++) {
      final x = motion.wind - delay - k * 1.67;
      final emission = t - x;
      final airborne = who == Friend.tangyuan;
      final origin =
          airborne
              ? mouth +
                  Offset(
                    7.2 * math.sin(1.57 * emission) +
                        3.1 * math.sin(2.75 * emission),
                    3 * math.sin(2 * emission),
                  )
              : mouth;
      for (int j = 0; j < 4; j++) {
        final p = (x - j * .066) / 1.11;
        if (p <= 0 || p >= 1) continue;
        final a = motion.cold * _hold(p, .03, .21, .39, .98) * (1 - .12 * j);
        final size = 2 + 14 * p + 2 * math.sin(math.pi * p);
        final at =
            origin +
            Offset(
              sign *
                  (82 * (1 - math.pow(1 - p, 2).toDouble()) +
                      2 * math.sin(5 * p + j)),
              -(airborne ? 44 : 18) * p -
                  47 * p * p +
                  math.sin(3 * p + j * 1.94) * 4.7,
            );
        pool(
          at.dx,
          at.dy,
          size * 1.47,
          size * 1.32,
          0xffedfaff,
          a * .55,
          angle: -sign * p * .64,
        );
        oval(
          at.dx,
          at.dy,
          size * 1.71,
          size * 1.43,
          0xfffcfdff,
          a * .21,
          angle: -sign * p * .52,
        );
      }
    }
  }

  void sparks(double age, int count, {bool rising = false}) {
    if (age < 0 || age > 1.62) return;
    final rand = math.Random(rising ? 914 : 423);
    for (int i = 0; i < count; i++) {
      final delay = rand.nextDouble() * .43;
      final xv = rand.nextDouble();
      final rise = rand.nextDouble();
      final size = 1 + rand.nextDouble() * 1.65;
      final p = (age - delay) / (.59 + .60 * rise);
      if (p <= 0 || p >= 1) continue;
      final a = _hold(p, 0, .09, .38, .97);
      final x =
          rising
              ? 340 + (xv - .5) * (60 + p * 100) + 7 * math.sin(p * 6 + i)
              : 343 + 51 * delay + 28 * xv + (102 + 134 * xv) * p;
      final y =
          rising
              ? 1069 - (90 + 119 * rise) * p - 21 * xv
              : 1036 -
                  41 * rise -
                  (158 + 80 * rise) * p +
                  (82 + 48 * xv) * p * p;
      final rad = size * (1 - p * .59);
      pool(x, y, rad * 4.7, rad * 4.7, 0xffff7730, .51 * a);
      oval(
        x,
        y,
        rad * (rising ? 1.65 : 3.1),
        rad * (rising ? 2.8 : 1.48),
        p > .34 ? 0xffff5a34 : 0xffffa333,
        a,
        angle: rising ? .21 * math.sin(i + p) : -0.69 + .86 * p,
      );
      oval(x, y, rad * .94, rad * 1.12, 0xffffe8a1, .84 * a);
    }
  }

  void flurries() {
    final s = motion.wind;
    sparks(motion.ignite - .035, 10, rising: true);
    if (s < 0 || s > 3.74) return;
    final r = math.Random(723);
    for (int i = 0; i < 112; i++) {
      final start =
          i < 28 ? .02 + r.nextDouble() * .65 : .82 + r.nextDouble() * 1.47;
      final speed = .78 + r.nextDouble() * .64;
      final p = (s - start) / speed;
      final y0 = 179 + 956 * r.nextDouble();
      final size = 1.25 + 2.68 * r.nextDouble();
      final fall = 56 + 121 * r.nextDouble();
      if (p <= 0 || p >= 1) continue;
      final x = -17 + p * 725;
      final y = y0 + fall * (p - .45) + 22 * math.sin(p * 5.21 + i);
      final foreground = y > 858;
      final avoidFace = (y > 736 && y < 1002 && x > 129 && x < 550);
      final opacity = _hold(p, 0, .11, .89, 1) * (avoidFace ? .16 : .56);
      final speedLine = size * (2.42 + 3.37 * motion.gust);
      final a = math.atan2(fall + 115 * math.cos(p * 5.21 + i), 725);
      if (foreground && i % 5 == 0) {
        pool(x, y, 27, 6, 0xfff1fbff, .26 * opacity, angle: a);
      }
      oval(x, y, speedLine, size * 1.02, 0xfff6fcff, opacity, angle: a);
    }
    // Two low veils of powder move in front of the wood at ground level.
    for (final (start, y0) in [(1.14, 1126.0), (1.84, 1192.0)]) {
      final p = (s - start) / 1.46;
      if (p < 0 || p > 1) continue;
      final x = p * 1010 - 165;
      final y = y0 - 35 * math.sin(3.28 * p);
      final a = _hold(p, .04, .29, .57, 1);
      pool(x, y, 164, 26, 0xffe8f6ff, .26 * a, angle: -.1);
      pool(x - 85, y + 7, 91, 13, 0xfff4fbff, .41 * a, angle: -.08);
      pool(x + 45, y - 18, 77, 9, 0xfff4fbff, .36 * a, angle: -.08);
    }
  }
}
