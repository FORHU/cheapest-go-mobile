import 'package:cheapest_go_mobile/shared/lib/env.dart';

/// Things that are built, and whether this build sells them.
///
/// Apart from [FlagKey] in `flags.dart`, which is a runtime store for experiments. This is
/// decided once, at build time, by which environment the binary was made for — there is no
/// toggling it on a handset, because it is not a question about this person.

/// Golf: built, and not on sale in production.
///
/// Every course, booking and screen stays in the app and keeps working on a staging build,
/// which is the point — the way to look at golf is to install the staging build, not to check
/// out a branch. A production build simply offers no way in: no Golf segment on the landing,
/// no Golf half of Stay & Play, and `/golf` goes home.
///
/// Derived from [AppEnvironment] rather than a flag of its own, because the question is
/// exactly "is this the build we sell?" and that is already answered. `.env.release` sets
/// `APP_ENV=production`; a dev or staging build does not, so golf is there by default for
/// everyone who should see it and absent for everyone who should not.
///
/// The web half of this is `golfVisible()` in app-v2, and the two have to agree: the mobile
/// app opens the same `/golf` pages in a web view for some flows.
bool get golfVisible => golfVisibleIn(env.appEnv);

/// The rule on its own, so it can be asserted for every environment.
///
/// `env` is a `final` read once at startup — correct for a value baked in at build time, and
/// the reason the rule is separated from the reading of it rather than tested through a
/// mutable global nothing else needs.
bool golfVisibleIn(AppEnvironment appEnv) => appEnv != AppEnvironment.production;

/// Airport lounges (LoungePair): on the flight results, on the page that compares an airport's, on
/// a flight's confirmation and on its page under Trips, and the Lounges tab on the home page.
///
/// A build says when it shows them, with `--dart-define=SHOW_LOUNGES=true` or `false`, because they
/// also need an api-v2 with `LOUNGE_PROVIDER=loungepair` behind them. Left out, a production build
/// hides them and any other shows them. The web half is `loungesVisible()` in app-v2, read from
/// `NEXT_PUBLIC_SHOW_LOUNGES`: switch the two together.
bool get loungesVisible =>
    loungesVisibleIn(env.appEnv, const String.fromEnvironment('SHOW_LOUNGES'));

/// The rule on its own, so it can be asserted for every environment.
bool loungesVisibleIn(AppEnvironment appEnv, String shown) => switch (shown) {
    'true' => true,
    'false' => false,
    _ => appEnv != AppEnvironment.production,
};
