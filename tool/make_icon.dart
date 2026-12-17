// Builds the launcher icon, the Play icon source and the splash icon from the brand
// mark. Run with:
//   dart run tool/make_icon.dart && dart run flutter_launcher_icons
//
// The mark (assets/images/airanggo_mark.png) is a wide wordmark on transparency. Three
// problems for a launcher icon, all fixed here rather than by hand:
//
//   * Its own margin. The supplied artwork is square with the wordmark floating in the
//     middle — 180px of empty space above and below a 512px canvas. Scaling that as if it
//     were the mark shrinks the ink by a third before anything else happens, so the mark is
//     trimmed to its ink first and the margin this file adds is the only one.
//   * Transparent, and the legacy icon is not masked. So that one is laid on white.
//   * Wide. A w x h mark centred in a circle of diameter D fits when w^2 + h^2 <= D^2, and
//     Android crops an adaptive icon to the inner 72 of its 108dp layer. That diagonal, not
//     a scale factor anyone picks, is what caps a wordmark — see _adaptiveFit.
//
// Nothing here assumes the current artwork's proportions. Send a squarer mark and it comes
// out bigger on its own, because the fit is computed from the mark rather than configured.
import 'dart:io';
import 'dart:math';
import 'package:image/image.dart' as img;

const _src = 'assets/images/airanggo_mark.png';
const _legacyOut = 'assets/images/airanggo_icon_src.png';
const _foregroundOut = 'assets/images/airanggo_icon_fg.png';

/// The Android 12 launch window's icon (`windowSplashScreenAnimatedIcon` in values-v31).
///
/// Written here because it was a hand-made copy of the adaptive foreground, and a copy is a
/// thing that stops being true: changing the launcher icon alone leaves the splash showing
/// the previous mark on every cold start, which looks like the app failed to update. It
/// cannot be the same bytes any more either — the foreground is sized for an inset the
/// splash does not apply, so it needs its own fit.
const _splashOut = 'android/app/src/main/res/drawable-xxxhdpi/splash_icon.png';
const _canvas = 1024;

/// What Android guarantees it will draw: the inner 72dp of the 108dp adaptive layer. Content
/// outside it is the launcher's to crop, and every mask shape sits inside it.
const _safeZone = 72 / 108;

/// What flutter_launcher_icons writes into ic_launcher.xml: `<inset android:inset="16%">`
/// around the foreground. It regenerates that file on every run, so this is not ours to
/// delete — editing it out lasts until the next `dart run flutter_launcher_icons`.
///
/// It has to be compensated for instead. The tool's inset and a scale factor here multiply,
/// and that is exactly how the icon ended up at 42% of a layer showing 67%: this file sized
/// the mark to 62% of its canvas as if it owned the safe zone, and the inset took another
/// third off afterwards. So size against the canvas the inset leaves, not the whole one.
const _toolInset = 0.16;
const _afterInset = 1 - _toolInset * 2;

/// The legacy icon is drawn as supplied — no mask, no inset — so it only wants enough margin
/// not to look poured into the corners.
const _legacyScale = 0.88;

/// A pixel counts as ink if it is neither transparent nor near-white. Both matter: the mark
/// arrives on transparency, but a mark exported on white would otherwise "fill" its canvas
/// and defeat the trim entirely.
bool _ink(img.Pixel p) =>
    p.a > 16 && (p.r * 0.299 + p.g * 0.587 + p.b * 0.114) < 245;

img.Image _trim(img.Image im) {
    var x0 = im.width, y0 = im.height, x1 = -1, y1 = -1;
    for (var y = 0; y < im.height; y++) {
        for (var x = 0; x < im.width; x++) {
            if (!_ink(im.getPixel(x, y))) continue;
            if (x < x0) x0 = x;
            if (y < y0) y0 = y;
            if (x > x1) x1 = x;
            if (y > y1) y1 = y;
        }
    }
    if (x1 < 0) return im; // all blank: leave it alone and let the caller see the problem
    return img.copyCrop(im, x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1);
}

/// The largest the mark can be and still survive a circular mask of diameter [d].
///
/// Fitting to the width instead would put the ends of a wide mark outside the circle, where
/// a round launcher clips them; fitting to a fixed box wastes most of the circle for a mark
/// that is not square. The diagonal is the only bound that is tight for every aspect ratio.
({int w, int h}) _adaptiveFit(img.Image mark, double d) {
    final ratio = mark.width / mark.height;
    final h = d / sqrt(ratio * ratio + 1);
    return (w: (ratio * h).round(), h: h.round());
}

img.Image _place(img.Image mark, int w, int h, {required bool onWhite}) {
    final canvas = img.Image(width: _canvas, height: _canvas, numChannels: 4);
    img.fill(canvas, color: onWhite
        ? img.ColorRgba8(255, 255, 255, 255)
        : img.ColorRgba8(0, 0, 0, 0));
    final resized = img.copyResize(mark, width: w, height: h,
        interpolation: img.Interpolation.cubic);
    img.compositeImage(canvas, resized,
        dstX: ((_canvas - w) / 2).round(), dstY: ((_canvas - h) / 2).round());
    return canvas;
}

/// Refuses to run unless ic_launcher.xml insets the foreground by exactly [_toolInset].
///
/// The compensated sizing is only right while the tool keeps insetting by that much. If a
/// version stops, or changes the figure, the mark is drawn larger than the safe zone and a
/// round launcher clips the ends off the wordmark — hard to attribute later, easy to catch
/// here. Checked before anything is written, so a mismatch leaves the committed icons alone
/// instead of replacing them with ones nobody has looked at.
///
/// Comments are stripped first: that file explains the inset, and a check that reads prose
/// as markup would trip over the note left to prevent this very mistake.
void _requireKnownInset() {
    final xml = File('android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml');
    if (!xml.existsSync()) return;   // not generated yet; flutter_launcher_icons writes it next
    final markup = xml.readAsStringSync().replaceAll(RegExp(r'<!--[\s\S]*?-->'), '');
    final declared = RegExp(r'android:inset="(\d+)%"').firstMatch(markup);
    final expected = (_toolInset * 100).round();
    if (declared == null || int.parse(declared.group(1)!) != expected) {
        stderr.writeln('${xml.path} insets the foreground by '
            '${declared?.group(1) ?? "nothing"}, but this tool sizes the mark for $expected%. '
            'Set _toolInset to match, or the icon is clipped or shrunk.');
        exit(1);
    }
}

void main() {
    _requireKnownInset();
    final raw = img.decodePng(File(_src).readAsBytesSync());
    if (raw == null) {
        stderr.writeln('could not read $_src');
        exit(1);
    }
    final mark = _trim(raw);
    final ratio = mark.width / mark.height;
    stdout.writeln('source ${raw.width}x${raw.height} -> trimmed to ink '
        '${mark.width}x${mark.height} (${ratio.toStringAsFixed(2)}:1)');

    // Divided by _afterInset so the mark lands on the safe circle once the tool has inset it.
    // The foreground PNG therefore looks almost edge-to-edge on its own, which is correct —
    // it is never drawn at this size.
    final fit = _adaptiveFit(mark, _canvas * _safeZone / _afterInset);
    File(_foregroundOut).writeAsBytesSync(
        img.encodePng(_place(mark, fit.w, fit.h, onWhite: false)));

    final box = _canvas * _legacyScale;
    final lw = ratio >= 1 ? box : box * ratio;
    final lh = ratio >= 1 ? box / ratio : box;
    File(_legacyOut).writeAsBytesSync(
        img.encodePng(_place(mark, lw.round(), lh.round(), onWhite: true)));

    // The launch window reserves the same two thirds for its icon, but insets nothing, so
    // this is the uncompensated fit. Transparent: the system paints @color/splash_background
    // behind it, the same white the launcher background and _StartingView use.
    final splash = _adaptiveFit(mark, _canvas * _safeZone);
    File(_splashOut).writeAsBytesSync(
        img.encodePng(_place(mark, splash.w, splash.h, onWhite: false)));

    final onLayer = fit.h / _canvas * _afterInset * 100;
    stdout.writeln('adaptive foreground: ${fit.w}x${fit.h} on the ${_canvas}px canvas, '
        'which the tool insets to ${onLayer.round()}% of the layer tall -> $_foregroundOut');
    stdout.writeln('legacy icon: ${lw.round()}x${lh.round()} on white -> $_legacyOut');
    stdout.writeln('splash icon: ${splash.w}x${splash.h} -> $_splashOut');
}
