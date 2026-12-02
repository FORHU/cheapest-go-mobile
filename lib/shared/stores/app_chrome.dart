/// What is currently over the page, for whatever has to keep out of its way.
///
/// Two facts, both written by whichever screen or overlay is showing and read by the support
/// launcher, which floats above every route and so can see none of them for itself.
///
/// They live here rather than beside the launcher because the things that *report* them are
/// spread across the app: a shell, a screen with a booking bar, a tip card drawn inline. The
/// shared layer may not import `app/` (Rule 1 of `tools/validate_architecture.dart`), so a
/// notifier declared up there is one that shared code cannot write to — which is how the
/// first version of this got the architecture check to fail.
library;

import 'package:flutter/foundation.dart';

/// How many sheets, dialogs and cards are up, across every navigator.
///
/// The launcher steps aside while any is, rather than floating over a sheet's own buttons.
/// Counted rather than a flag because they nest: a dialog over a sheet is two, and the
/// launcher comes back only when both have gone.
final ValueNotifier<int> popupsShowing = ValueNotifier<int>(0);

/// How tall the bottom bar is on the screen showing now, or zero where there is none.
///
/// The launcher is mounted once above every route, so it cannot see the Scaffold it is
/// floating over and cannot ask whether that Scaffold has a bar. V2 never had to: on the web
/// the bar is on every page, so a constant 92px clearance was always right. Mobile pushes
/// `/hotels`, `/hotel/:id` and the whole checkout outside the shell, where that constant left
/// the button hanging in the middle of nothing.
///
/// Reported *without* the safe-area inset, because the launcher adds that itself. The shell
/// states its own height; everything else uses `ReportsBottomBar`, which measures.
final ValueNotifier<double> bottomBarHeight = ValueNotifier<double>(0);
