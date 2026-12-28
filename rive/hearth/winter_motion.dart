part of 'hearth.dart';

// Apply motion on top of the rig's pose for this frame. Restoring before
// advancing the state machine keeps additive movements from accumulating.
class _Joint {
  final rive.Component part;
  _Joint(this.part);
  bool changed = false;
  late double x, y, angle, width, height;
  void pose({
    double dx = 0,
    double dy = 0,
    double turn = 0,
    double sx = 1,
    double sy = 1,
    bool absolute = false,
  }) {
    assert(!changed);
    changed = true;
    x = part.x;
    y = part.y;
    angle = part.rotation;
    width = part.scaleX;
    height = part.scaleY;
    part
      ..x = x + dx
      ..y = y + dy
      ..rotation = angle + turn
      ..scaleX = absolute ? sx : width * sx
      ..scaleY = absolute ? sy : height * sy;
  }

  void restore() {
    if (!changed) return;
    part
      ..x = x
      ..y = y
      ..rotation = angle
      ..scaleX = width
      ..scaleY = height;
    changed = false;
  }

  void pivot(double a, double px, double py, {double dx = 0, double dy = 0}) {
    final u = math.cos(a), v = math.sin(a);
    pose(
      dx: dx + px * (1 - u) + py * v,
      dy: dy + py * (1 - u) - px * v,
      turn: a,
    );
  }
}

double _pulse(double x, double peak, double width) {
  final z = (x - peak) / width;
  return math.exp(-z * z);
}

double _ease(double x, double a, double b) {
  final q = ((x - a) / (b - a)).clamp(0.0, 1.0);
  return q * q * (3 - 2 * q);
}

double _hold(double x, double a, double b, double c, double d) =>
    _ease(x, a, b) * (1 - _ease(x, c, d));

class _Beat {
  // All timings are seconds since an input. A gust may start at any time.
  static const snuff = 1.82;
  final double t, wind, pet, toggle, ignite, starAge;
  final bool lit;
  final Friend? touched;
  _Beat(
    this.t,
    this.wind,
    this.pet,
    this.toggle,
    this.ignite,
    this.starAge,
    this.lit,
    this.touched,
  );

  double get cold =>
      lit ? 1 - _ease(toggle, .04, .46) : _ease(toggle, .04, .52);
  double get relieved => _hold(ignite, .12, .49, 1.13, 1.7);
  double get alert => _hold(wind, .10, .48, .72, 1.16);
  double get huddle => _hold(wind, 1.01, 1.54, 1.98, 2.4);
  double get launch => _pulse(ignite, .32, .21) * _ease(ignite, 0, .14);
  double get curious => _pulse(pet, .48, .48) * _ease(pet, 0, .18);
  double get hello =>
      touched == Friend.tangyuan ? _hold(pet, 0, .34, 1.18, 1.83) : 0;
  double get dip =>
      touched == Friend.tangyuan
          ? _pulse(pet, .13, .09) * _ease(pet, 0, .06)
          : 0;
  double get leap =>
      touched == Friend.tangyuan
          ? _pulse(pet, .54, .25) * _ease(pet, .09, .23)
          : 0;
  double get peek =>
      touched == Friend.chick
          ? -1
          : touched == Friend.seal
          ? 1
          : 0;
  double get glance => peek * _hold(pet, .0, .18, .75, 1.36);
  double get alarm => _pulse(wind, 2.42, .30);
  double get gust => strength(wind);
  double strength(double s) =>
      .43 * _pulse(s, .78, .25) +
      .63 * _pulse(s, 1.47, .27) +
      .91 * _pulse(s, 1.93, .28) +
      .24 * _pulse(s, 2.56, .39);
  double get bend =>
      .31 * _pulse(wind, .85, .19) +
      .51 * _pulse(wind, 1.56, .24) +
      .87 * _pulse(wind, 1.985, .30) +
      .16 * _pulse(wind, 2.53, .21);
  double get ash => _hold(wind, 1.72, 2.17, 2.46, 3.42);
  double get snowBlow => _hold(wind, .03, .79, 2.03, 3.46);

  double tremble(Friend f, {double lag = 0}) {
    final i = f.index.toDouble();
    final q = wind - i * .105 - lag;
    final s1 = _pulse(q, 1.85, .22);
    final s2 = _pulse(q, 2.68, .31);
    final s3 = _pulse(q, 3.70, .35);
    final s4 = _pulse(q, 4.73, .30);
    final amount = s1 * .5 + (s2 + s3 * .89 + s4 * .66) * cold;
    return amount *
        math.sin((q * 2 * math.pi) * (5.0 + i * .49) + .43 * math.sin(q * 11));
  }

  double treeTurn(bool near) {
    final s = wind - (near ? .114 : 0);
    final drift =
        (near ? .010 : .008) * math.sin(1.68 * t + (near ? .36 : 1.1)) +
        .0043 * math.sin(t * 2.74 + (near ? -.4 : .3));
    final arrival = .041 * _pulse(s, .44, .23) - .012 * _pulse(s, .77, .19);
    final rush =
        .085 * _pulse(s, 1.17, .23) +
        .103 * _pulse(s, 1.69, .23) -
        .030 * _pulse(s, 2.13, .18) +
        .024 * _pulse(s, 2.45, .23) -
        .009 * _pulse(s, 2.81, .20) +
        .004 * _pulse(s, 3.16, .33);
    return drift + (near ? 1.0 : .78) * (arrival + rush);
  }

  void landscape(_Layer land, _Layer flame) {
    final a = treeTurn(true), b = treeTurn(false);
    land.joint('Front root').pivot(a, 150, -29.15);
    land.joint('Rear root').pivot(b, 47.5, -21.3);
    land.joint('Front pine shade').pose(dx: 55 * a, turn: .36 * a);
    land.joint('Rear pine shade').pose(dx: 42 * b, turn: .4 * b);
    land
        .joint('Low cloud arrival')
        .pose(dx: 17 * _hold(wind, .3, 2.03, 2.1, 5.94), dy: 4 * gust);
    land
        .joint('Snow')
        .pose(
          dx:
              54 * _ease(wind, .05, .91) +
              76 * _ease(wind, 1.07, 2.22) -
              130 * _ease(wind, 2.26, 8.6),
        );
    final push = bend * (1 + .055 * math.sin(28 * t));
    // The two axes at +/- 45° produce a shear about the coals. The base
    // remains horizontal and the tips lean and shorten as the wind rises.
    final h = (.744 * push).clamp(0.0, .85);
    final narrow = math.sqrt(1 - h), wide = math.sqrt(1 + h);
    final taper = 1 - .216 * h * h / .55;
    flame
        .joint('Bend')
        .pose(
          turn: math.atan2(wide, narrow) - math.pi / 4,
          sy: wide * taper,
          sx: narrow * taper,
        );
    flame.joint('内焰轴').pose(turn: -.135 * push, sy: 1 - .16 * push);
    flame
        .joint('Updraft')
        .pivot(.57 * push, 243, 35, dx: 46 * push, dy: 20 * push);
    flame
        .joint('Blown smoke')
        .pose(dx: 69 * ash + 5 * math.sin(t * 2.17), dy: 12 * ash);
  }

  void actors(Map<Friend, _Layer> cast) {
    _tangyuan(cast[Friend.tangyuan]!);
    _campers(cast[Friend.chick]!, cast[Friend.seal]!);
  }

  void _campers(_Layer bird, _Layer seal) {
    final breeze = .054 * math.sin(t * 3.8) + .028 * math.sin(t * 6.13);
    final scarf =
        breeze - .98 * strength(wind + .12) - .15 * gust * math.sin(t * 19);
    bird.joint('围巾尾').pivot(scarf, 9, -37);
    final held = cold + .85 * huddle * (1 - cold);
    final l = tremble(Friend.chick, lag: .039),
        r = tremble(Friend.seal, lag: .034);
    bird.joint('左翅').pivot(-.57 * held + .065 * l, 14, -30);
    bird.joint('右翅轴').pose(turn: .92 * held + .072 * l - .18 * launch);
    seal.joint('左臂').pivot(-.98 * held + .093 * r, 34, -51);
    seal.joint('右臂轴').pose(turn: 1.01 * held - .09 * r - .23 * launch);
    seal.joint('领').pivot(-.135 * gust + .02 * r, -9, -18);
    final brow = -.21 * cold + .22 * alert + .29 * huddle;
    seal.joint('左眉').pose(turn: brow, dy: -8 * alert + 7 * huddle);
    seal.joint('右眉').pose(turn: -brow, dy: -8 * alert + 7 * huddle);
    for (final isBird in [true, false]) {
      final actor = isBird ? bird : seal;
      final dir = isBird ? 1.0 : -1.0;
      final q = wind - (isBird ? 0 : .21);
      final eyes =
          1 -
          .89 * _hold(q, 1.25, 1.58, 2.12, 2.4) -
          .83 * _pulse(q, 2.83, .18) * cold -
          .78 * _pulse(q, 3.8, .15) * cold;
      final sight = 1.25 + 4 * curious + 3 * alarm + 2 * relieved;
      actor.joint('视线轴X2').pose(dx: dir * sight - 6 * alert, sy: eyes);
    }
  }

  // Eyes lead a turn, cheeks and hands arrive later, crown settles last.
  double get turn => peek * _hold(pet, .09, .45, .88, 1.51);
  double get squeeze => math.max(
    _hold(wind, 1.36, 1.6, 2.09, 2.35),
    cold * (_pulse(wind, 2.93, .20) + .86 * _pulse(wind, 3.88, .16)),
  );
  double get joy => math.max(
    relieved,
    math.max(
      _hold(pet, .45, .63, .86, 1.02) * peek.abs(),
      touched == Friend.tangyuan ? _hold(pet, .31, .47, .92, 1.12) : 0.0,
    ),
  );
  double get hug => math.max(huddle, cold);
  double get recoil => _pulse(wind, 1.95, .39);
  // Lift the gaze with the first light, follow its arc, then ease back down.
  double get starProgress => starAge / 1.6;
  double get stargaze => lit ? _hold(starProgress, 0, .19, 1.08, 1.52) : 0;
  double get track => (_ease(starProgress, .10, .89) * 2 - 1) * stargaze;
  double get look =>
      glance * 9 - 12 * alert + 3 * math.sin(t * 1.4) - 3 * recoil + track * 9;
  double get watch =>
      3.0 +
      1.6 * math.sin(1.8 * t) +
      4.7 * alarm -
      6 * alert -
      3.5 * curious +
      2.6 * launch -
      2 * joy -
      11 * stargaze;
  double get sway =>
      .064 * math.sin(t * 2.1) +
      .027 * math.sin(t * 3.55 + .78) +
      .146 * turn -
      .16 * alert +
      .31 * recoil -
      .102 * alarm +
      .057 * tremble(Friend.tangyuan) +
      .218 * launch -
      .14 * relieved +
      .34 * hello * math.sin((pet - .24) * 5.4) +
      .139 * track;
  double get drift =>
      7.2 * math.sin(1.57 * t) +
      3.1 * math.sin(2.75 * t) +
      25 * turn -
      10 * alert +
      39 * recoil -
      12 * alarm +
      9 * launch +
      4.85 * tremble(Friend.tangyuan) +
      17 * hello * math.sin((pet - .3) * 4.01) +
      9 * track;
  double get height =>
      (9 * math.sin(2.0 * t) + 2 * math.sin(t * 3.91 + .3)) * (1 - .66 * hug) -
      11 * turn.abs() -
      12 * alert -
      18 * recoil +
      21 * cold -
      21 * alarm +
      2.4 * tremble(Friend.tangyuan, lag: .04) -
      49 * launch +
      7 * _pulse(ignite, .66, .145) +
      13 * dip -
      46 * leap +
      7 * hello * _pulse(pet, .90, .14) -
      14 * stargaze;
  double get squash =>
      .021 * math.sin(3.86 * t + .2) +
      .085 * recoil +
      .085 * cold -
      .14 * launch +
      .08 * _pulse(ignite, .61, .18) +
      .2 * dip -
      .09 * leap +
      .08 * hello * _pulse(pet, .92, .13);

  void _tangyuan(_Layer actor) {
    final surprised = math.max(alert, math.max(alarm, launch));
    final tick = tremble(Friend.tangyuan);
    final blink =
        (1 - .94 * surprised) *
        (_pulse(t % 4.43, .91, .072) + .90 * _pulse(t % 6.14, 3.38, .066));
    for (final sign in [-1, 1]) {
      final left = sign < 0;
      final wink =
          left && touched == Friend.tangyuan
              ? _hold(pet, 1.26, 1.36, 1.52, 1.68)
              : 0.0;
      final lids = math.max(squeeze, math.max(wink, joy));
      final flatten = math.max(lids, blink);
      final arc = _ease(lids, .54, .92);
      final wide =
          (1 + .22 * surprised - .10 * cold + .04 * math.sin(t * 2.1)) *
          (1 - .96 * flatten);
      final dx = look + sign * (surprised * 1.8 + joy * 1.65 + .6);
      final dy = watch + flatten * 2.8 - .9 * surprised;
      actor
          .joint(left ? '左眼' : '右眼')
          .pose(
            dx: dx,
            dy: dy,
            sx: (1 + .15 * surprised) * (1 - .997 * arc),
            sy: wide,
            turn: -sign * .23 * squeeze,
          );
      actor
          .joint(left ? '笑眼左' : '笑眼右')
          .pose(
            dx: dx,
            dy: dy,
            absolute: true,
            sx: .001 + 1.18 * arc,
            sy: .001 + arc * (1.30 - 2.42 * squeeze),
            turn: -sign * .62 * squeeze,
          );

      final phase = t * 2.0 - sign * .52;
      final lagged = tremble(Friend.tangyuan, lag: left ? .036 : .07);
      final wave = hello * math.sin(pet * 7.5 + sign * .82);
      final point = math.max(0.0, turn * sign);
      final flare = .35 * alert + launch + .82 * leap;
      final palm = hug * (1 - .5 * alarm);
      final lateral =
          sign *
              (3.4 * math.sin(phase) -
                  29 * palm -
                  9 * relieved +
                  6 * flare +
                  6 * wave +
                  4 * point) -
          9 * recoil +
          2.2 * lagged;
      final vertical =
          7 * math.sin(phase + 1.04) +
          3.0 * math.sin(3.77 * t + sign) +
          22 * palm +
          (left ? 4 : -4) * palm -
          16 * point -
          25 * flare -
          18 * hello -
          14 * wave +
          12 * relieved +
          4 * lagged +
          (left ? -18 : 4) * alert -
          17 * math.max(0.0, sign * track);
      actor
          .joint(left ? '左气囊轴' : '右气囊轴')
          .pose(
            dx: lateral,
            dy: vertical,
            turn: .25 * math.sin(phase) + sign * .21 * flare,
            sx: 1 - .09 * flare + .07 * palm,
            sy: 1 + .105 * flare - .054 * palm + .043 * wave,
          );
    }
    final shake = 1 - .98 * cold * (1 - .81 * alarm);
    actor
        .joint('嘴')
        .pose(
          dx: look * .83,
          dy: watch * .82 + 1.1 * tick + 2 * surprised,
          sx: (1.24 + .58 * joy - .21 * surprised - .1 * cold) * shake,
          sy:
              (1.07 +
                  1.15 * surprised +
                  .62 * joy +
                  .68 * cold +
                  .50 * tick -
                  .47 * squeeze) *
              shake,
        );
    actor
        .joint('顶包轴')
        .pose(
          dx: 2.3 * math.sin(t * 2.31) + 4.1 * gust - 3 * launch,
          dy: -2 * math.sin(t * 3.1 + .6) + 4 * recoil - 3 * alarm - 3.4 * leap,
          turn: .09 * math.sin(t * 2.53) + .16 * recoil,
          sy: 1 + .044 * math.sin(t * 4.12) - .085 * recoil,
        );
  }
}
