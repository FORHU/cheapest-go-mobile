/// Tells the support launcher how tall the bar it is floating over is.
///
/// The launcher is mounted once, above every route, so it cannot see the Scaffold underneath
/// and cannot ask whether that Scaffold has a bottom bar. It is told instead, through
/// `bottomBarHeight` — and until now only the shell told it. Screens pushed outside the shell
/// that carry a bar of their own said nothing, so the launcher used its no-bar clearance of
/// 16 and sat on top of the button: on the property page it covered the Reserve button's
/// right-hand half, which is the same complaint the shell's own report was added to fix.
library;

import 'package:flutter/material.dart';

import 'package:cheapest_go_mobile/shared/stores/app_chrome.dart';

/// Wraps a `bottomNavigationBar` and reports its height for as long as it is on screen.
///
/// **Measured, not declared.** A bar built from padding and a Row has no height anybody wrote
/// down, and a constant copied beside it is a constant that goes stale the first time the bar
/// gains a line. This reads the rendered box after the frame.
///
/// **The safe-area inset is taken back off.** These bars pad themselves by
/// `viewPadding.bottom` so their content clears the gesture bar, and the launcher adds that
/// same inset to whatever it is told. Reporting the measured height whole would count it
/// twice and leave the launcher floating a thumb's width too high.
///
/// **Restores rather than zeroes.** A push leaves the screen below mounted, so a reporter
/// that cleared the value on dispose would report zero for a screen that still has a bar —
/// the property page, revealed again when the checkout pops. Each one puts back whatever it
/// found, which makes the reports a stack, matching the navigator's own.
class ReportsBottomBar extends StatefulWidget {
    const ReportsBottomBar({required this.child, super.key});

    final Widget child;

    @override
    State<ReportsBottomBar> createState() => _ReportsBottomBarState();
}

class _ReportsBottomBarState extends State<ReportsBottomBar> {
    final _box = GlobalKey();
    double? _restore;

    @override
    void didChangeDependencies() {
        super.didChangeDependencies();
        _restore ??= bottomBarHeight.value;
        _report();
    }

    @override
    void didUpdateWidget(covariant ReportsBottomBar old) {
        super.didUpdateWidget(old);
        _report();
    }

    /// After the frame, never during it: the launcher's builder is an ancestor of this route,
    /// and writing to the notifier mid-build would dirty a widget already built this frame.
    void _report() {
        WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            final box = _box.currentContext?.findRenderObject() as RenderBox?;
            if (box == null || !box.hasSize) return;
            final safe = MediaQuery.viewPaddingOf(context).bottom;
            final height = box.size.height - safe;
            bottomBarHeight.value = height > 0 ? height : 0;
        });
    }

    @override
    void dispose() {
        final restore = _restore ?? 0;
        WidgetsBinding.instance.addPostFrameCallback((_) => bottomBarHeight.value = restore);
        super.dispose();
    }

    @override
    Widget build(BuildContext context) => KeyedSubtree(key: _box, child: widget.child);
}
