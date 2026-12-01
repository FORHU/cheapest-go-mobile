import 'package:flutter/material.dart';
import 'package:cheapest_go_mobile/features/golf/views/golf_view.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/features/hotels/views/hotel_results_view.dart';
import 'package:cheapest_go_mobile/shared/components/ui_kit.dart';
import 'package:cheapest_go_mobile/shared/flags/features.dart';

/// The Stay & Play tab: hotels and golf near the arrival airport, side by side
/// behind one Hotels | Golf switch. Composes the two features, so it lives in
/// the app layer.
class StayPlayView extends StatefulWidget {
  const StayPlayView({this.initialTab = 0, super.key});

  /// 0 hotels, 1 golf.
  final int initialTab;

  @override
  State<StayPlayView> createState() => _StayPlayViewState();
}

class _StayPlayViewState extends State<StayPlayView> {
  /// Hotels unless golf is on sale and golf was asked for.
  ///
  /// `/stay?tab=golf` is a real link people and notifications hold, and it arrives as
  /// `initialTab: 1`. Without this it would still open the golf half on a build that shows no
  /// way to get there — the switch would be gone and golf on screen regardless.
  int _wanted(int tab) => golfVisible ? tab : 0;

  late int _tab = _wanted(widget.initialTab);

  @override
  void didUpdateWidget(StayPlayView old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) _tab = _wanted(widget.initialTab);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppLocalizations.of(context)!.mobile_nav_stayAndPlay, style: Theme.of(context).textTheme.headlineLarge?.copyWith(fontSize: 26)),
                const SizedBox(height: 12),
                // Only the switch goes, not the screen: without golf this is the hotel list
                // near the arrival airport, which stands on its own. A one-sided switch is
                // worse than none — it reads as a control that has stopped working.
                if (golfVisible)
                  SegmentedTabs(
                    labels: const ['Hotels', 'Golf'],
                    selected: _tab,
                    onChanged: (i) => setState(() => _tab = i),
                  ),
              ],
            ),
          ),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: IndexedStack(
              index: _tab,
              children: const [
                HotelResultsView(showBack: false),
                GolfView(showBack: false),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
