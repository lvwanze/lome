// Inputs correspond to the existing Rive state machines.
// ignore_for_file: deprecated_member_use
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_svg/flutter_svg.dart' as svg;
import 'package:rive/rive.dart' as rive;

part 'snow_light.dart';
part 'winter_motion.dart';
part 'gust_details.dart';

class _Layer {
  final rive.File file;
  final rive.Artboard board;
  final rive.StateMachine machine;
  final Map<String, _Joint> _joints = {};

  _Joint joint(String name) => _joints.putIfAbsent(name, () {
    final part = board.component(name);
    if (part == null) throw StateError('Missing $name on ${board.name}');
    return _Joint(part);
  });

  void advance(double dt, {bool manual = false}) {
    for (final joint in _joints.values) {
      joint.restore();
    }
    if (manual) {
      board.advance(dt);
    } else {
      machine.advanceAndApply(dt);
    }
  }

  _Layer(this.file, this.board, this.machine);

  static Future<_Layer> load(
    Uint8List bytes, {
    String? board,
    String? machine,
  }) async {
    final f =
        (await rive.File.decode(bytes, riveFactory: rive.Factory.flutter))!;
    final art = board == null ? f.defaultArtboard()! : f.artboard(board)!;
    final sm =
        machine == null
            ? art.defaultStateMachine()!
            : art.stateMachine(machine)!;
    return _Layer(f, art, sm);
  }

  void draw(Canvas c, double x, double y, double scale) {
    c.save();
    c.translate(x, y);
    c.scale(scale);
    final renderer = rive.Renderer.make(c);
    board.draw(renderer);
    renderer.dispose();
    c.restore();
  }

  void dispose() {
    for (final joint in _joints.values) {
      joint.part.dispose();
    }
    machine.dispose();
    board.dispose();
    file.dispose();
  }
}

enum Friend { chick, seal, tangyuan }

/// One landscape and its actors. The caller owns the clock and the canvas.
class Hearth {
  static const fps = 60;
  static const framesPerLoop = 54 * fps;
  static const gustFrame = 288;
  static const relightFrame = 612;
  static const starFrame = 20 * fps;
  static const tangyuanFrame = 29 * fps;
  static const chickFrame = 38 * fps;
  static const sealFrame = 47 * fps;
  int _frame = 0;
  double _lastStar = double.negativeInfinity;
  final _Layer _terrain, _fire;
  final Map<Friend, _Layer> _friends;
  double seconds = 0;
  double light = 1;
  bool lit = true;
  double _lastPet = -10;
  double _lastIgnition = -10;
  double _lightAtToggle = 1;
  double _lastToggle = -10;
  double _windStart = -100;
  bool _blowOutPending = false;
  late _Beat _beat;
  Friend? _pet;
  final Picture star;
  late final _flame = _fire.machine.boolean('lit')!;
  late final _cheer = _fire.machine.trigger('cheer')!;
  late final _greetings = {
    Friend.chick: _friends[Friend.chick]!,
    Friend.seal: _friends[Friend.seal]!,
  }.map((key, value) => MapEntry(key, value.machine.trigger('pet')!));
  Hearth._(this._terrain, this._fire, this._friends, this.star) {
    // Only this instance moves the smile arcs by hand. The default home
    // state machine and the guide continue to key their opacity normally.
    final face =
        _friends[Friend.tangyuan]!.board.animationNamed('Hearth face')!;
    face.apply();
    face.dispose();
    // Let the seal's breathing and blink start out of phase with the bird.
    _friends[Friend.seal]!.machine.advanceAndApply(.89);
    advance(0);
  }

  static Future<Hearth> load() async {
    Future<Uint8List> bytes(String name) async {
      final path = name == 'star' ? 'scene/home/star.svg' : 'rive/$name.riv';
      return Uint8List.sublistView(await rootBundle.load('assets/$path'));
    }

    final terrain = await _Layer.load(
      await bytes('welcome'),
      board: 'SnowIsland',
      machine: 'Home',
    );
    final fire = await _Layer.load(await bytes('fire'));
    final chick = await _Layer.load(await bytes('user2'));
    final seal = await _Layer.load(await bytes('avatar'));
    final ball = await _Layer.load(await bytes('tangyuan'));
    final star = await svg.vg.loadPicture(
      svg.SvgBytesLoader(await bytes('star')),
      null,
    );
    return Hearth._(terrain, fire, {
      Friend.chick: chick,
      Friend.seal: seal,
      Friend.tangyuan: ball,
    }, star.picture);
  }

  /// One 60 Hz step of the 54 s sequence. Only the cues wrap, not the rigs.
  void playFrame() {
    switch (_frame) {
      case gustFrame:
        gust();
      case relightFrame:
        setLit(true);
      case starFrame:
        _lastStar = seconds;
      case tangyuanFrame:
        pet(Friend.tangyuan);
      case chickFrame:
        pet(Friend.chick);
      case sealFrame:
        pet(Friend.seal);
    }
    advance(1 / fps);
    _frame = (_frame + 1) % framesPerLoop;
  }

  void gust() {
    if (seconds - _windStart < 2.9) return;
    _windStart = seconds;
    _blowOutPending = lit;
  }

  void setLit(bool value) {
    _blowOutPending = false;
    if (lit == value) return;
    _lightAtToggle = light;
    _lastToggle = seconds;
    lit = value;
    _flame.value = value;
    if (value) _lastIgnition = seconds;
  }

  void pet(Friend friend) {
    _pet = friend;
    _lastPet = seconds;
    _greetings[friend]?.fire();
    if (lit) _cheer.fire();
  }

  /// Interactive mode uses elapsed seconds instead of calling [playFrame].
  void advance(double dt) {
    seconds += dt;
    if (_blowOutPending && seconds - _windStart >= _Beat.snuff - 1e-7) {
      setLit(false);
    }
    // Match the 12-frame ignition and 27-frame fade of the source glow.
    final k = ((seconds - _lastToggle) * 60 / (lit ? 12 : 27)).clamp(0.0, 1.0);
    light =
        _lightAtToggle + ((lit ? 1 : 0) - _lightAtToggle) * k * k * (3 - 2 * k);
    _terrain.advance(dt);
    _fire.advance(dt);
    for (final entry in _friends.entries) {
      entry.value.advance(dt, manual: entry.key == Friend.tangyuan);
    }
    _beat = _Beat(
      seconds,
      seconds - _windStart,
      seconds - _lastPet,
      seconds - _lastToggle,
      seconds - _lastIgnition,
      seconds - _lastStar,
      lit,
      _pet,
    );
    _beat.landscape(_terrain, _fire);
    _beat.actors(_friends);
    for (final layer in [_terrain, _fire, ..._friends.values]) {
      // Native advance() advances clocks; updatePass commits new world transforms.
      layer.board.updatePass();
    }
  }

  /// Draw onto a canvas scaled to the 680 × 1492 scene.
  void paint(Canvas c) {
    final p = _Light(c, seconds, light, _lastPet, _lastIgnition, _pet, _beat);
    p.sky(star);
    p.land(_terrain);
    p.snow();
    p.breeze();
    p.company(_friends);
    p.hearth(_fire);
    p.flurries();
  }

  void dispose() {
    for (final input in <rive.Input>[_flame, _cheer, ..._greetings.values]) {
      input.dispose();
    }
    star.dispose();
    for (final item in [_terrain, _fire, ..._friends.values]) {
      item.dispose();
    }
  }
}
