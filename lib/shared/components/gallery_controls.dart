/// The two things every photo gallery in the app needs and none of them had.
///
/// Swiping works, once nothing is swallowing the gesture — but it is invisible. Somebody who
/// does not think to drag a photograph sees one picture and a row of dots, and the dots read
/// as decoration rather than as a control. Arrows say "there is more here" without being
/// told, which is the whole reason they exist.
library;

import 'package:flutter/material.dart';

/// A left or right arrow, laid over the edge of a gallery.
///
/// Hidden at the ends rather than disabled: a greyed-out arrow on the first photograph asks
/// the viewer to work out why it is dead, and the dots already say where in the set they are.
class GalleryArrow extends StatelessWidget {
    const GalleryArrow({
        required this.forward,
        required this.visible,
        required this.onTap,
        this.semanticLabel,
        super.key,
    });

    /// Right-pointing when true.
    final bool forward;

    /// Whether there is a photograph to go to in this direction.
    final bool visible;
    final VoidCallback onTap;
    final String? semanticLabel;

    /// Big enough to hit with a thumb. The visible circle is smaller; the padding around it
    /// is part of the target, which is why the tap area is built from the outside in.
    static const _target = 44.0;

    @override
    Widget build(BuildContext context) {
        if (!visible) return const SizedBox.shrink();

        return Align(
            alignment: forward ? Alignment.centerRight : Alignment.centerLeft,
            child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Semantics(
                    button: true,
                    label: semanticLabel,
                    child: Material(
                        color: const Color(0x66000000),
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                            onTap: onTap,
                            child: SizedBox(
                                width: _target,
                                height: _target,
                                child: Icon(
                                    forward ? Icons.chevron_right_rounded : Icons.chevron_left_rounded,
                                    size: 26,
                                    color: Colors.white,
                                ),
                            ),
                        ),
                    ),
                ),
            ),
        );
    }
}

/// What a photograph shows while its bytes are still arriving.
///
/// The pictures are not in our database — it holds their addresses, and the files sit on the
/// supplier's CDN at roughly 150KB each. Until this, a photograph that had not arrived was
/// simply nothing: the card went blank and then snapped to an image, which reads as the app
/// having lost its place rather than as loading.
class GalleryLoading extends StatelessWidget {
    const GalleryLoading({required this.background, this.icon, this.iconColor, super.key});

    final Color background;
    final IconData? icon;
    final Color? iconColor;

    @override
    Widget build(BuildContext context) {
        return ColoredBox(
            color: background,
            child: icon == null
                ? const SizedBox.expand()
                : Center(child: Icon(icon, size: 34, color: iconColor)),
        );
    }
}

/// Wraps `Image.network`'s `loadingBuilder` so a half-arrived photograph keeps its place.
///
/// `progress == null` is the frame the image is ready on; anything else means bytes are still
/// coming. The placeholder fills the same box, so nothing moves when the picture lands.
ImageLoadingBuilder galleryLoadingBuilder(Widget placeholder) =>
    (context, child, progress) => progress == null ? child : placeholder;
