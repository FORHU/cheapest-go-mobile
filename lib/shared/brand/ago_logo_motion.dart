import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:cheapest_go_mobile/shared/brand/ago_logo_art.dart';

/// The AirangGo lockup assembling itself, holding while the app loads, and flying away.
///
/// A port of the storefront's `AgoLogoMotion` at `intro="assembly" idle="shimmer" exit="fly"`,
/// which is the combination the storefront ships. The other intros, draw-on styles, idles and
/// exits in that file are not here: porting thirty variants to carry one is work with no
/// reader, and a second can be added the day a second is asked for.
///
/// Timing, easing and offsets are the storefront's own numbers so both brands open the same
/// way. Where one looks arbitrary it is because it is quoted, not chosen.
///
/// The exit is not on a timer. [ready] says the thing being waited for has arrived, and the
/// logo leaves on the later of that and its own settling — so a fast start is never cut
/// mid-assembly, and a slow one never sits on a finished animation.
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

const _introMs = 1320;

/// How long the logo rests after assembling before it is willing to leave.
///
/// Without it a start that finishes during the last frames of the intro reads as a flinch:
/// the mark arrives and is gone in the same breath.
const _holdMs = 250;

/// Assembly and hold are one controller rather than an animation and a `Timer` after it.
///
/// A timer started from the animation's future begins whenever the microtask queue happens
/// to drain, not at the frame the intro ended, so the hold was neither 250ms nor reliably
/// the same 250ms twice. One timeline cannot drift against itself.
const _assembleMs = _introMs + _holdMs;

const _exitMs = 900;
const _shimmerMs = 2000;

/// Where the intro ends inside [_assembleMs]; after this the logo is simply resting.
const _assembled = _introMs / _assembleMs;

/// The band of light is 34% as wide as the mark, so it reaches 17% either side of its centre.
const _bandHalf = 0.17;

/// `cubic-bezier(.16,1,.3,1)` — the storefront's settle.
const _out = Cubic(0.16, 1, 0.3, 1);

/// `cubic-bezier(.5,0,.9,.6)` — the plane accelerating away.
const _away = Cubic(0.5, 0, 0.9, 0.6);

class _AgoLogoMotionState extends State<AgoLogoMotion> with TickerProviderStateMixin {
  late final _assemble =
      AnimationController(vsync: this, duration: const Duration(milliseconds: _assembleMs));
  late final _exit =
      AnimationController(vsync: this, duration: const Duration(milliseconds: _exitMs));
  late final _shimmer =
      AnimationController(vsync: this, duration: const Duration(milliseconds: _shimmerMs));

  /// The intro has played and the hold has elapsed, so leaving is allowed.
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
    // a handset that turned animations off midway would otherwise strand a half-built logo.
    if (_started) return;
    _started = true;
    _calm = MediaQuery.disableAnimationsOf(context);

    if (_calm) {
      // Nothing moves, so there is nothing to settle: the mark is simply there, and may
      // leave the moment the app is ready.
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

  /// A stagger inside the assembly, written in the storefront's milliseconds rather than in
  /// fractions of the whole.
  double _slot(int fromMs, int toMs, {Curve curve = _out}) =>
      Interval(fromMs / _assembleMs, toMs / _assembleMs, curve: curve).transform(_assemble.value);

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

            // `reach` and `far` are measured against the whole screen rather than the logo:
            // the parts come in from off the edge of it, and the plane leaves past a corner.
            final screen = math.max(box.maxWidth, box.maxHeight);

            return Center(
              child: SizedBox(
                width: width,
                height: agoViewHeight * unit,
                child: _Stage(
                  state: this,
                  unit: unit,
                  width: width,
                  height: agoViewHeight * unit,
                  reach: screen / 2 / unit,
                  far: screen / unit,
                ),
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
    required this.height,
    required this.reach,
    required this.far,
  });

  final _AgoLogoMotionState state;
  final double unit;
  final double width;
  final double height;
  final double reach;
  final double far;

  @override
  Widget build(BuildContext context) {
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
        return Opacity(
          // `delay: ms - 320` on a 900ms exit: the plane is most of the way gone before the
          // rest begins to go, which is what makes it read as the plane leaving rather than
          // the screen dimming.
          opacity: 1 -
              const Interval((_exitMs - 320) / _exitMs, 1, curve: Curves.easeInOut)
                  .transform(state._exit.value),
          child: Transform.scale(
            scale: state._calm ? 1.0 : _pulse(),
            child: _shimmered(
              Stack(
                clipBehavior: Clip.none,
                children: [
                  _part(letterA, state._slot(0, 950), -reach, -reach * 0.35, -70),
                  _part(letterG, state._slot(60, 1010), 0, -reach, 80),
                  _part(letterD, state._slot(120, 1070), -reach * 0.7, reach, 60),
                  _part(letterO, state._slot(160, 1110), reach * 0.6, reach, -80),
                  // The whole "o" sits over the notched one and fades out as the plane
                  // arrives, then back in as it leaves, so the letter is only ever bitten
                  // while something is in the bite.
                  Positioned.fill(child: Opacity(opacity: _wholeO(), child: wholeO)),
                  _planeLayer(plane, planeSize),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// `scale(1) -> scale(1.06) -> scale(1)` over the intro's last 320ms: the parts landing.
  double _pulse() {
    final t = const Interval(1000 / _assembleMs, _assembled, curve: Curves.easeInOut)
        .transform(state._assemble.value);
    return 1 + 0.06 * math.sin(t * math.pi);
  }

  /// The un-notched "o": shown until the plane is nearly seated, and again once it has gone.
  double _wholeO() {
    if (state._calm) return 0;
    if (state._exit.value > 0) {
      // `[{opacity:0},{opacity:1}]` over the exit's first 200ms.
      return const Interval(0, 200 / _exitMs).transform(state._exit.value);
    }
    // `gapAt(640)`: opaque until 640ms, then out over 180ms.
    return 1 -
        const Interval(640 / _assembleMs, 820 / _assembleMs).transform(state._assemble.value);
  }

  /// One letter, flown in from `shift(dx, dy, deg)` to rest.
  ///
  /// CSS applies `translate` in the untransformed space and then rotates about the box's
  /// centre, so the translate goes outside and the rotate inside. Swapping them would send
  /// the part in along a different line than the storefront sends it.
  Widget _part(Widget art, double t, double dx, double dy, double deg) {
    final k = 1 - t;
    return Positioned.fill(
      child: Transform.translate(
        offset: Offset(dx * k * unit, dy * k * unit),
        child: Transform.rotate(angle: deg * k * math.pi / 180, child: art),
      ),
    );
  }

  Widget _planeLayer(Widget plane, double size) {
    // The seat, as an offset from the box's top-left. The artwork's viewBox starts at
    // (18,20), so that point is the box's own origin.
    final seatX = (agoPlaneCentreX - 18) * unit;
    final seatY = (agoPlaneCentreY - 20) * unit;

    final double dx, dy, deg;
    if (state._exit.value > 0) {
      // `seat() -> seat(far*0.87, -far*0.49)`: up and out past the top-right corner.
      final t = _away.transform(state._exit.value);
      dx = far * 0.87 * t;
      dy = -far * 0.49 * t;
      deg = 0;
    } else {
      final k = 1 - state._slot(260, 1210);
      dx = reach * k;
      dy = -reach * 0.6 * k;
      deg = 120 * k;
    }

    return Positioned(
      left: seatX - size / 2 + dx * unit,
      top: seatY - size / 2 + dy * unit,
      width: size,
      height: size,
      child: Transform.rotate(angle: deg * math.pi / 180, child: plane),
    );
  }

  /// The idle shine: a band of light crossing the mark, then resting.
  ///
  /// `srcATop` keeps it inside the drawn pixels, which is what the storefront's silhouette
  /// mask is for. Here the drawn logo is its own mask, so there is no second copy of the
  /// artwork to keep in step with the first.
  Widget _shimmered(Widget child) {
    // Only once the mark is whole: a shine crossing parts still in flight reads as a glitch.
    if (state._calm || state._leaving || state._assemble.value < _assembled) return child;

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
