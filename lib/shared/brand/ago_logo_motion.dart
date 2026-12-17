import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:cheapest_go_mobile/shared/brand/ago_logo_art.dart';

/// The AirangGo lockup drawing itself in neon, holding while the app loads, and flying away.
///
/// A port of the storefront's `AgoLogoMotion` at `intro="draw" drawStyle="neon"
/// idle="shimmer" exit="fly"`. The other intros, draw-on styles and exits in that file are
/// not here: porting thirty variants to carry one is work with no reader, and a second can
/// be added the day a second is asked for.
///
/// Timing, easing and offsets are the storefront's own numbers so both brands open the same
/// way. Where one looks arbitrary it is because it is quoted, not chosen.
///
/// The exit is not on a timer alone. [ready] says the thing being waited for has arrived,
/// and the logo leaves on the later of that and its own floor — so a fast start is never cut
/// mid-draw, and a slow one never sits on a finished animation.
class AgoLogoMotion extends StatefulWidget {
  const AgoLogoMotion({super.key, required this.ready, this.onDone, this.semanticLabel});

  /// Whether the thing being waited for has arrived.
  final bool ready;

  /// Called once the exit has finished and the logo is off the screen.
  ///
  /// Whatever is waiting on the splash should wait for this rather than for [ready], or the
  /// screen is taken away mid-flight.
  final VoidCallback? onDone;

  final String? semanticLabel;

  @override
  State<AgoLogoMotion> createState() => _AgoLogoMotionState();
}

/// Where the neon finishes drawing, flickering and handing over to the solid letters.
const _introMs = 3250;

/// How long the mark stays before it is willing to leave, drawing included.
///
/// Deliberately longer than the intro, and deliberately a floor rather than a target: the
/// animation is the point of the screen, and a warm start that resolves in 300ms would
/// otherwise show a quarter of it. The cost is honest and worth stating — every launch now
/// takes this long, including the ones that had nothing to wait for.
const _minOnScreenMs = 5000;

const _exitMs = 900;
const _shimmerMs = 2000;

/// Where the intro ends inside [_minOnScreenMs]; after this the mark is simply resting.
const _rested = _introMs / _minOnScreenMs;

/// The band of light is 34% as wide as the mark, so it reaches 17% either side of its centre.
const _bandHalf = 0.17;

/// `cubic-bezier(.16,1,.3,1)` — the storefront's settle.
const _out = Cubic(0.16, 1, 0.3, 1);

/// `cubic-bezier(.45,0,.25,1)` — `ink()`'s default, the speed a tube bends at.
const _soft = Cubic(0.45, 0, 0.25, 1);

/// `cubic-bezier(.5,0,.9,.6)` — the plane accelerating away.
const _away = Cubic(0.5, 0, 0.9, 0.6);

/// The sign warming up: eight held values over 520ms, not a fade.
///
/// `steps(1,end)` in the storefront, which is why these are read as a lookup rather than
/// interpolated — a smooth version of this is a pulse, not a flicker.
const _flickerSteps = <double>[1, 0.25, 1, 0.4, 1, 1, 0.55, 1];

class _AgoLogoMotionState extends State<AgoLogoMotion> with TickerProviderStateMixin {
  /// Drawing and resting are one controller rather than an animation and a `Timer` after it.
  ///
  /// A timer started from the animation's future begins whenever the microtask queue happens
  /// to drain, not at the frame the intro ended, so the rest was neither the length asked
  /// for nor reliably the same length twice. One timeline cannot drift against itself.
  late final _assemble =
      AnimationController(vsync: this, duration: const Duration(milliseconds: _minOnScreenMs));
  late final _exit =
      AnimationController(vsync: this, duration: const Duration(milliseconds: _exitMs));
  late final _shimmer =
      AnimationController(vsync: this, duration: const Duration(milliseconds: _shimmerMs));

  /// The mark has drawn itself and stayed its floor, so leaving is allowed.
  bool _settled = false;
  bool _leaving = false;
  bool _started = false;

  /// Whether the handset has asked for no animation.
  bool _calm = false;

  @override
  void initState() {
    super.initState();
    _assemble.addStatusListener((status) {
      if (status != AnimationStatus.completed) return;
      _settled = true;
      _maybeLeave();
    });
    _exit.addStatusListener((status) {
      if (status == AnimationStatus.completed) widget.onDone?.call();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // MediaQuery is not readable in initState, and this is read once rather than per build:
    // a handset that turned animations off midway would otherwise strand a half-drawn logo.
    if (_started) return;
    _started = true;
    _calm = MediaQuery.disableAnimationsOf(context);

    if (_calm) {
      // Nothing moves, so there is nothing to wait out: the mark is simply there, and may
      // leave the moment the app is ready. The floor is a floor on an animation, and with
      // no animation it would just be the app being slow on purpose.
      _assemble.value = 1;
      _settled = true;
      _maybeLeave();
      return;
    }
    _assemble.forward(from: 0);
    _shimmer.repeat();
  }

  @override
  void didUpdateWidget(AgoLogoMotion old) {
    super.didUpdateWidget(old);
    if (widget.ready && !old.ready) _maybeLeave();
  }

  void _maybeLeave() {
    if (_leaving || !_settled || !widget.ready || !mounted) return;
    _leaving = true;
    _shimmer.stop();
    _exit.forward(from: 0);
  }

  @override
  void dispose() {
    _assemble.dispose();
    _exit.dispose();
    _shimmer.dispose();
    super.dispose();
  }

  /// A moment inside the timeline, written in the storefront's milliseconds rather than in
  /// fractions of the whole.
  double _at(int fromMs, int toMs, {Curve curve = Curves.linear}) =>
      Interval(fromMs / _minOnScreenMs, toMs / _minOnScreenMs, curve: curve)
          .transform(_assemble.value);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: widget.semanticLabel,
      liveRegion: true,
      child: ExcludeSemantics(
        child: LayoutBuilder(
          builder: (context, box) {
            // `width:min(72%,420px)` on `.agm-box`, at the aspect the artwork is drawn.
            final width = math.min(box.maxWidth * 0.72, 420.0);
            final unit = width / agoViewWidth;

            // Measured against the whole screen rather than the logo: the plane leaves past
            // a corner of it, not past the edge of the mark.
            final far = math.max(box.maxWidth, box.maxHeight) / unit;

            return Center(
              child: SizedBox(
                width: width,
                height: agoViewHeight * unit,
                child: _Stage(state: this, unit: unit, width: width, far: far),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The logo itself.
///
/// Split out so the five [SvgPicture]s are built once per layout rather than once per frame.
/// They are the expensive part — each parses and rasterises a path — and rebuilding them
/// inside the animation's builder would do that work sixty times a second during the exact
/// moment the app is trying to start.
class _Stage extends StatelessWidget {
  const _Stage({
    required this.state,
    required this.unit,
    required this.width,
    required this.far,
  });

  final _AgoLogoMotionState state;
  final double unit;
  final double width;
  final double far;

  @override
  Widget build(BuildContext context) {
    final height = agoViewHeight * unit;
    final letterA = SvgPicture.string(agoLetterA, width: width, height: height);
    final letterG = SvgPicture.string(agoLetterG, width: width, height: height);
    final letterD = SvgPicture.string(agoLetterD, width: width, height: height);
    final letterO = SvgPicture.string(agoLetterO, width: width, height: height);
    final wholeO = SvgPicture.string(agoLetterOWhole, width: width, height: height);
    final planeSize = agoPlaneSize * unit;
    final plane = SvgPicture.string(agoPlane, width: planeSize, height: planeSize);

    return AnimatedBuilder(
      animation: Listenable.merge([state._assemble, state._exit, state._shimmer]),
      builder: (context, _) {
        // `fillIn(2450, 400)`: the solid letters are not there at all until the tube has
        // finished bending itself into their shape.
        final solid = state._calm ? 1.0 : state._at(2450, 2850);

        return Opacity(
          // `delay: ms - 320` on a 900ms exit: the plane is most of the way gone before the
          // rest begins to go, which is what makes it read as the plane leaving rather than
          // the screen dimming.
          opacity: 1 -
              const Interval((_exitMs - 320) / _exitMs, 1, curve: Curves.easeInOut)
                  .transform(state._exit.value),
          child: _shimmered(
            Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(child: Opacity(opacity: solid, child: letterA)),
                Positioned.fill(child: Opacity(opacity: solid, child: letterG)),
                Positioned.fill(child: Opacity(opacity: solid, child: letterD)),
                Positioned.fill(child: Opacity(opacity: solid, child: letterO)),
                // The whole "o" sits over the notched one and fades out as the plane
                // arrives, then back in as it leaves, so the letter is only ever bitten
                // while something is in the bite.
                Positioned.fill(
                  child: Opacity(opacity: solid * _wholeO(), child: wholeO),
                ),
                // The tube goes over the letters and under the plane, as `pad()` inserts it.
                if (!state._calm) Positioned.fill(child: _tube()),
                _planeLayer(plane, planeSize),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tube() {
    // `vanish(svg, 650, 2600)` under `play(tube, flicker, 520, {delay: 1950})`. The flicker
    // is the tube's own opacity and the vanish is the layer's; multiplying them is what the
    // two nested elements did.
    final opacity = _flicker() * (1 - state._at(2600, 3250));
    if (opacity <= 0) return const SizedBox.shrink();

    return CustomPaint(
      painter: _NeonPainter(
        // `ink(..., 1200, i * 110)` per ring, all four passes of it together.
        drawn: [
          for (var i = 0; i < agoRings.length; i++)
            state._at(i * 110, i * 110 + 1200, curve: _soft),
        ],
        opacity: opacity,
      ),
    );
  }

  /// The sign warming up: held values, not a ramp.
  double _flicker() {
    final t = state._at(1950, 2470);
    if (t <= 0 || t >= 1) return 1;
    return _flickerSteps[(t * _flickerSteps.length).floor().clamp(0, _flickerSteps.length - 1)];
  }

  /// The un-notched "o": shown until the plane is nearly seated, and again once it has gone.
  double _wholeO() {
    if (state._calm) return 0;
    if (state._exit.value > 0) {
      // `[{opacity:0},{opacity:1}]` over the exit's first 200ms.
      return const Interval(0, 200 / _exitMs).transform(state._exit.value);
    }
    // `gapAt(2550)`: opaque until the plane is almost down, then out over 180ms.
    return 1 - state._at(2550, 2730);
  }

  Widget _planeLayer(Widget plane, double size) {
    // The seat, as an offset from the box's top-left. The artwork's viewBox starts at
    // (18,20), so that point is the box's own origin.
    final seatX = (agoPlaneCentreX - 18) * unit;
    final seatY = (agoPlaneCentreY - 20) * unit;

    final double dx, dy, deg, scale, fade;
    if (state._exit.value > 0) {
      // `seat() -> seat(far*0.87, -far*0.49)`: up and out past the top-right corner.
      final t = _away.transform(state._exit.value);
      dx = far * 0.87 * t;
      dy = -far * 0.49 * t;
      deg = 0;
      scale = 1;
      fade = 1;
    } else if (state._calm) {
      dx = dy = deg = 0;
      scale = fade = 1;
    } else {
      // `planeLands(2350)`: in from `seat(-150, 70, 12, 0.3)` over 600ms, fading over 200.
      final k = 1 - state._at(2350, 2950, curve: _out);
      dx = -150 * k;
      dy = 70 * k;
      deg = 12 * k;
      scale = 1 - 0.7 * k;
      fade = state._at(2350, 2550);
    }

    return Positioned(
      left: seatX - size / 2 + dx * unit,
      top: seatY - size / 2 + dy * unit,
      width: size,
      height: size,
      child: Opacity(
        opacity: fade,
        child: Transform.rotate(
          angle: deg * math.pi / 180,
          child: Transform.scale(scale: scale, child: plane),
        ),
      ),
    );
  }

  /// The idle shine: a band of light crossing the mark, then resting.
  ///
  /// `srcATop` keeps it inside the drawn pixels, which is what the storefront's silhouette
  /// mask is for. Here the drawn logo is its own mask, so there is no second copy of the
  /// artwork to keep in step with the first.
  Widget _shimmered(Widget child) {
    // Only once the mark is solid: a shine crossing a tube still bending reads as a glitch.
    if (state._calm || state._leaving || state._assemble.value < _rested) return child;

    // `rest: 0.3` — the band crosses during the first 70% of the loop and the remainder is
    // a pause, so it reads as an occasional sweep rather than a strobe.
    final swept = math.min(1.0, state._shimmer.value / 0.7);
    // `translateX(-120%) -> translateX(310%)`, as the band's centre.
    final centre = -1.2 + 4.3 * swept + _bandHalf;

    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (rect) => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Colors.transparent, Colors.white.withValues(alpha: 0.85), Colors.transparent],
        stops: [
          (centre - _bandHalf).clamp(0.0, 1.0),
          centre.clamp(0.0, 1.0),
          (centre + _bandHalf).clamp(0.0, 1.0),
        ],
      ).createShader(rect),
      child: child,
    );
  }
}

/// The outlines, built once. They are constants in the artwork's own space, so there is one
/// set of them however many times the splash is shown.
final List<Path> _rings = [
  for (final (_, points) in agoRings) _polygon(points),
];

Path _polygon(String points) {
  final v = points.split(RegExp(r'\s+')).where((s) => s.isNotEmpty).map(double.parse).toList();
  final path = Path()..moveTo(v[0], v[1]);
  for (var i = 2; i + 1 < v.length; i += 2) {
    path.lineTo(v[i], v[i + 1]);
  }
  return path..close();
}

/// Three soft passes and a bright core, drawn as far along each outline as it has got.
class _NeonPainter extends CustomPainter {
  const _NeonPainter({required this.drawn, required this.opacity});

  /// How much of each ring has been bent into shape, 0 to 1.
  final List<double> drawn;

  /// The tube's own opacity: the flicker and the hand-over fade, already multiplied.
  final double opacity;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / agoViewWidth;
    canvas.save();
    // Into the artwork's space, whose origin is its viewBox corner rather than zero. Stroke
    // widths then scale with everything else, which is why they are written in its units.
    canvas.scale(unit);
    canvas.translate(-18, -20);

    for (var i = 0; i < _rings.length; i++) {
      final t = drawn[i];
      if (t <= 0) continue;
      // A finished ring is its own path. Only the ones still being drawn pay for metrics,
      // which keeps the cost on the first second rather than on every frame after it.
      final path = t >= 1 ? _rings[i] : _upTo(_rings[i], t);
      final tint = Color(agoNeonTint[agoRings[i].$1]!);

      for (final (width, alpha) in agoNeonGlow) {
        canvas.drawPath(path, _stroke(width, tint.withValues(alpha: alpha * opacity)));
      }
      canvas.drawPath(
        path,
        _stroke(agoNeonCoreWidth, Color(agoNeonCore).withValues(alpha: opacity)),
      );
    }
    canvas.restore();
  }

  Paint _stroke(double width, Color colour) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = colour;

  static Path _upTo(Path path, double t) {
    final out = Path();
    for (final metric in path.computeMetrics()) {
      out.addPath(metric.extractPath(0, metric.length * t), Offset.zero);
    }
    return out;
  }

  @override
  bool shouldRepaint(_NeonPainter old) =>
      old.opacity != opacity || !_sameDrawn(old.drawn, drawn);

  static bool _sameDrawn(List<double> a, List<double> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}
