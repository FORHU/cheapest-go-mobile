import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/app/router/auth_gate.dart';
import 'package:cheapest_go_mobile/app/startup.dart';
import 'package:cheapest_go_mobile/app/support_chat.dart';
import 'package:cheapest_go_mobile/shared/flags/features.dart';
import 'package:cheapest_go_mobile/shared/tips/tip_anchor.dart';
import 'package:cheapest_go_mobile/shared/brand/ago_logo_motion.dart';
import 'package:cheapest_go_mobile/app/router/v2_bottom_nav.dart';
import 'package:cheapest_go_mobile/features/lounges/views/lounges_view.dart';
import 'package:cheapest_go_mobile/features/onboarding/stores/onboarding_store.dart';
import 'package:cheapest_go_mobile/features/onboarding/views/onboarding_view.dart';
import 'package:cheapest_go_mobile/features/ai_chat/views/ai_chat_view.dart';
import 'package:cheapest_go_mobile/shared/stores/app_refresh.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_scale.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:cheapest_go_mobile/app/router/stay_play_view.dart';
import 'package:cheapest_go_mobile/features/airports/views/airport_hub_view.dart';
import 'package:cheapest_go_mobile/features/auth/api/auth_api.dart';
import 'package:cheapest_go_mobile/features/auth/stores/auth_store.dart';
import 'package:cheapest_go_mobile/features/profile/views/account_view.dart';
import 'package:cheapest_go_mobile/features/legal/lib/legal_documents.dart';
import 'package:cheapest_go_mobile/features/legal/views/help_view.dart';
import 'package:cheapest_go_mobile/features/legal/views/legal_view.dart';
import 'package:cheapest_go_mobile/features/auth/views/auth_code_error_view.dart';
import 'package:cheapest_go_mobile/features/auth/views/forgot_password_view.dart';
import 'package:cheapest_go_mobile/features/auth/views/reset_password_view.dart';
import 'package:cheapest_go_mobile/features/auth/views/login_view.dart';
import 'package:cheapest_go_mobile/features/auth/views/register_view.dart';
import 'package:cheapest_go_mobile/features/flights/lib/flight_search_query.dart';
import 'package:cheapest_go_mobile/features/flights/views/flight_checkout_view.dart';
import 'package:cheapest_go_mobile/features/flights/views/flight_search_view.dart';
import 'package:cheapest_go_mobile/shared/stores/trip_search_store.dart';
import 'package:cheapest_go_mobile/features/golf/lib/golf_rules.dart';
import 'package:cheapest_go_mobile/features/golf/views/golf_book_view.dart';
import 'package:cheapest_go_mobile/features/golf/views/golf_booking_view.dart';
import 'package:cheapest_go_mobile/features/golf/views/golf_course_view.dart';
import 'package:cheapest_go_mobile/features/golf/views/golf_view.dart';
import 'package:cheapest_go_mobile/features/home/views/home_view.dart';
import 'package:cheapest_go_mobile/features/hotels/views/booking_status_view.dart';
import 'package:cheapest_go_mobile/features/hotels/views/hotel_checkout_view.dart';
import 'package:cheapest_go_mobile/features/hotels/views/hotel_detail_view.dart';
import 'package:cheapest_go_mobile/features/hotels/views/destination_landing_view.dart';
import 'package:cheapest_go_mobile/features/hotels/views/hotel_results_view.dart';
import 'package:cheapest_go_mobile/features/about/views/about_view.dart';
import 'package:cheapest_go_mobile/features/map/views/map_view.dart';
import 'package:cheapest_go_mobile/features/profile/views/profile_view.dart';
import 'package:cheapest_go_mobile/features/trips/views/booking_detail_view.dart';
import 'package:cheapest_go_mobile/features/trips/views/invoice_view.dart';
import 'package:cheapest_go_mobile/features/trips/views/travel_document_view.dart';
import 'package:cheapest_go_mobile/features/trips/views/trips_view.dart';

/// Opens the support chat with [draft] in its box. The chat is there only for a signed-in account.
void _askTeam(BuildContext context, String draft) {
  if (!authStore.isAuthenticated) {
    context.push('/login');
    return;
  }
  supportChatStore.requestOpen(draft: draft);
}

/// FAOS `app/` layer: routes and the tab shell.
/// [gate] is what stands between a launch and the app. On in every build; a widget test that
/// is about some other screen turns it off rather than signing an account in first, because
/// otherwise every test in the repo would be a test of the gate. `test/app/auth_gate_test.dart`
/// and the gated case in `test/app/shell_test.dart` are where it is actually exercised.
GoRouter createAppRouter({bool gate = true}) => GoRouter(
      // `--dart-define=START_AT=/about` opens straight onto a screen, which is how a screen
      // under construction gets looked at before anything links to it. Defaults to the home
      // tab, so a release build behaves exactly as it always did.
      initialLocation: const String.fromEnvironment('START_AT', defaultValue: '/'),

      // The gate: no account, no app. See `auth_gate.dart` and ADR-0005 — this is the one
      // place mobile deliberately parts company with V2, which lets anyone browse signed out.
      redirect: gate ? (context, state) => routerGateRedirect(state.uri.toString()) : null,
      // Four now: startup finishing is as much a reason to re-ask the gate as signing in or
      // the server answering what an account owes, and the splash finishing its own
      // animation is the last of them — without it the gate would never be asked again
      // after readiness, and the splash would hold until something else happened to move.
      refreshListenable: GateListenable([
        appStartup,
        authStore,
        onboardingStore,
        splashHold,
      ]),

      // Counts sheets and dialogs so the Support launcher steps aside under them. Each branch
      // below has its own: a sheet opens on the nearest navigator, which is the branch's.
      observers: [PopupTracker()],

      routes: [
        GoRoute(path: splashPath, builder: (_, _) => const _StartingView()),
        GoRoute(path: onboardingPath, builder: (_, _) => const OnboardingView()),
        StatefulShellRoute.indexedStack(
          // The app fades up through the white the splash left behind, rather than the
          // platform's push.
          //
          // The splash's last act is the mark fading out on white; if the app then slid or
          // zoomed in over it, the handover would be two moves rather than one. A fade on
          // the same white is the only transition that cannot be seen starting.
          //
          // This is the shell's own page, and the branches are an `indexedStack`, so it is
          // built once and the tabs swap an index underneath it. Nothing here runs when
          // somebody changes tab — only when the app is entered, which is the moment this
          // is about.
          pageBuilder: (context, state, navigationShell) => CustomTransitionPage<void>(
            key: state.pageKey,
            transitionDuration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 420),
            child: MainScaffoldShell(navigationShell: navigationShell),
            transitionsBuilder: (context, animation, _, child) => FadeTransition(
              opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
              child: child,
            ),
          ),
          branches: [
            StatefulShellBranch(observers: [PopupTracker()], routes: [GoRoute(path: '/', builder: (_, _) => const HomeView())]),
            StatefulShellBranch(
              observers: [PopupTracker()],
              routes: [
                GoRoute(
                  path: '/stay',
                  builder: (_, state) => StayPlayView(initialTab: state.uri.queryParameters['tab'] == 'golf' ? 1 : 0),
                ),
              ],
            ),
            StatefulShellBranch(
              observers: [PopupTracker()],
              routes: [GoRoute(path: '/map', builder: (_, _) => const MapView())],
            ),
            // Kept as a branch so the shell's indexes do not move, but `/flights` is no longer a
            // screen of its own: it opens V2's search for the trip being planned (#47).
            StatefulShellBranch(
              observers: [PopupTracker()],
              routes: [GoRoute(path: '/flights', redirect: (_, _) => _flightSearchFromStore(), builder: (_, _) => const SizedBox.shrink())],
            ),
            StatefulShellBranch(observers: [PopupTracker()], routes: [GoRoute(path: '/trips', builder: (_, _) => const TripsView())]),
          ],
        ),
        // The same hotel and golf lists, opened as pages from Home, the airport
        // hub, checkout and trips.
        GoRoute(path: '/hotels', builder: (_, state) {
          final params = state.uri.queryParameters;
          return Scaffold(body: HotelResultsView(key: ValueKey(params['hotelId']),
            hotelId: params['hotelId'], hotelName: params['destination']));
        }),
        // V2's destination pages: a place's stays by its slug, as the web's own links name it.
        GoRoute(
          path: '/destinations/:slug',
          builder: (_, state) => DestinationLandingView(slug: state.pathParameters['slug'] ?? ''),
        ),
        // V2's lounges page: an airport's passes, from a flight card or the home page's own tab.
        GoRoute(
          path: '/lounges',
          redirect: (_, _) => loungesVisible ? null : '/',
          builder: (_, state) => LoungesView(params: state.uri.queryParameters),
        ),
        // Closed where golf is not on sale, the way the segment and the Stay & Play half are.
        // Hiding the ways in only stops people finding it; this is what stops a deep link, a
        // notification or an old bookmark reaching it. Home rather than an error, because on
        // these builds the page is not missing — it was never offered.
        GoRoute(
          path: '/golf',
          redirect: (_, _) => golfVisible ? null : '/',
          builder: (_, state) => Scaffold(body: GolfView(country: state.uri.queryParameters['country'])),
          routes: [
            GoRoute(
              path: 'bookings/:reference',
              builder: (context, state) => GolfBookingView(
                reference: state.pathParameters['reference']!,
                onAskTeam: (draft) => _askTeam(context, draft),
              ),
            ),
            GoRoute(
              path: ':slug',
              builder: (context, state) => GolfCourseView(
                slug: state.pathParameters['slug']!,
                date: state.uri.queryParameters['date'],
                players: int.tryParse(state.uri.queryParameters['players'] ?? '') ?? 2,
                onAskTeam: (draft) => _askTeam(context, draft),
              ),
              routes: [
                GoRoute(
                  path: 'book',
                  redirect: (_, state) =>
                      state.uri.queryParameters['teeTime'] == null ? '/golf/${state.pathParameters['slug']}' : null,
                  builder: (context, state) => ListenableBuilder(
                    listenable: authStore,
                    builder: (context, _) => GolfBookView(
                      slug: state.pathParameters['slug']!,
                      teeTimeId: state.uri.queryParameters['teeTime']!,
                      players: (int.tryParse(state.uri.queryParameters['players'] ?? '') ?? 2).clamp(1, 4),
                      date: state.uri.queryParameters['date'],
                      extras: parseExtras(state.uri.queryParameters['extras']),
                      signedIn: authStore.isAuthenticated,
                      leadName: authStore.user?.fullName ?? '',
                      email: authStore.user?.email,
                      onSignIn: () => context.push('/login'),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: '/profile',
          builder: (context, _) => ListenableBuilder(
            listenable: authStore,
            builder: (context, _) => ProfileView(
              isAuthenticated: authStore.isAuthenticated,
              userName: authStore.user?.fullName,
              userEmail: authStore.user?.email,
              onSignInTap: () => context.push('/login'),
              onRegisterTap: () => context.push('/register'),
              onSignOutTap: authStore.logout,
              onAccountTap: () => context.push('/account'),
            ),
          ),
        ),
        // V2's `/account`: profile, preferences, saved trips and price alerts. `?tab=saved`
        // and `?tab=alerts` open on those.
        GoRoute(
          path: '/account',
          builder: (context, state) => ListenableBuilder(
            listenable: authStore,
            builder: (context, _) {
              final user = authStore.user;
              final email = user?.email ?? '';
              return AccountView(
                email: email,
                displayName: user?.fullName ?? '',
                isAdmin: user?.role.name == 'admin',
                initialTab: switch (state.uri.queryParameters['tab']) {
                  'preferences' => 1,
                  'saved' => 2,
                  'alerts' => 3,
                  _ => 0,
                },
                onChangePassword: () => authApi.resetPassword(email),
                onDeleted: () async {
                  await authStore.logout();
                  if (context.mounted) context.go('/');
                },
              );
            },
          ),
        ),
        GoRoute(
          path: '/airport/:code',
          builder: (_, state) => AirportHubView(code: state.pathParameters['code']!.toUpperCase()),
        ),
        GoRoute(
          path: '/hotel/:id',
          builder: (_, state) => HotelDetailView(hotelId: state.pathParameters['id']!),
        ),
        GoRoute(
          path: '/checkout',
          builder: (context, state) => HotelCheckoutView(
            hotelId: state.uri.queryParameters['hotel'] ?? '',
            // The Offer, not the room: a prebook is made against one set of terms.
            roomId: state.uri.queryParameters['room'] ?? '',
            // The checkout needs to know who is booking, and the hotels feature may not reach
            // into the auth feature to find out. The two are composed here, which is the app
            // layer's job — the screen is handed an answer, not a store.
            guest: () {
              final user = authStore.user;
              return user == null
                  ? const CheckoutGuest()
                  : CheckoutGuest(
                      signedIn: true,
                      email: user.email,
                      firstName: user.firstName,
                      lastName: user.lastName,
                    );
            },
            onSignIn: () => context.push('/login'),
          ),
        ),
        // V2's AI chat. Outside the shell because V2's bar steps aside on `/ai-chat`
        // (`MobileBottomNav.tsx`): the conversation has the screen to itself. `?q=` is the
        // question a landing or search hands over, sent on arrival.
        GoRoute(
          path: '/ai-chat',
          builder: (_, state) => AiChatView(initialQuery: state.uri.queryParameters['q']),
        ),
        // V2's flight search and booking (#47). Every fare is api-v2's, from Duffel.
        GoRoute(
          path: '/flights/search',
          builder: (_, state) => FlightSearchView(params: state.uri.queryParameters),
        ),
        // V2 keeps `/flights/book` for links that still point at it and hands them to checkout.
        GoRoute(
          path: '/flights/book',
          redirect: (_, state) => state.uri.queryParameters['offerId'] == null
              ? '/'
              : Uri(path: '/flight-checkout', queryParameters: state.uri.queryParameters).toString(),
        ),
        GoRoute(
          path: '/flight-checkout',
          builder: (context, state) => ListenableBuilder(
            listenable: authStore,
            builder: (context, _) => FlightCheckoutView(
              params: state.uri.queryParameters,
              isSignedIn: () => authStore.isAuthenticated,
              onSignIn: () => context.push('/login'),
            ),
          ),
        ),
        // Outside the shell, as V2's booking detail is outside its list: a full screen with
        // its own way back, not a tab.
        GoRoute(
          path: '/trips/:id',
          builder: (_, state) => BookingDetailView(bookingId: state.pathParameters['id']!),
        ),
        // A booking's documents (#49), outside the shell like the booking itself. The kind is
        // what the link asked for; the screen checks it against what the booking has earned.
        GoRoute(
          path: '/trips/document/:id',
          builder: (_, state) => TravelDocumentView(
            bookingId: state.pathParameters['id']!,
            kind: state.uri.queryParameters['kind'],
          ),
        ),
        // Linked from the hotel confirmation email rather than from any screen, as on V2.
        GoRoute(
          path: '/trips/invoice/:id',
          builder: (_, state) => InvoiceView(
            bookingId: state.pathParameters['id']!,
            type: state.uri.queryParameters['type'],
            customerEmail: authStore.user?.email ?? '',
          ),
        ),
        // Where a stay booking is (#50), at V2's address. Outside the shell like the checkout
        // that hands over to it when a confirm has not settled, and reached from a stay in Trips.
        GoRoute(
          path: '/booking/:reference',
          builder: (_, state) => BookingStatusView(reference: state.pathParameters['reference']!),
        ),
        // Saved stays moved to Profile with #42 — V2 keeps them in Account, never among
        // bookings. The old path still lands somewhere sensible.
        GoRoute(path: '/saved', redirect: (_, _) => '/account?tab=saved'),
        GoRoute(path: '/login', builder: (_, _) => const LoginView()),
        GoRoute(path: '/register', builder: (_, _) => const RegisterView()),
        GoRoute(path: '/forgot-password', builder: (_, _) => const ForgotPasswordView()),
        // `?token=` is the whole credential here; the email writes this path for the web.
        GoRoute(
          path: '/reset-password',
          builder: (_, state) =>
              ResetPasswordView(token: state.uri.queryParameters['token'] ?? ''),
        ),
        // V2's path, so a failed OAuth round trip lands somewhere on both products.
        GoRoute(path: '/auth/auth-code-error', builder: (_, _) => const AuthCodeErrorView()),
        // Nothing links here yet: the account screen that carries V2's footer links is a later
        // slice. Reachable by deep link and by test until then.
        GoRoute(path: '/about', builder: (_, _) => const AboutView()),
        // The four legal documents and Help, each against its V2 counterpart (#44). Reached
        // by deep link and from within each other for now: V2 links them from its footer,
        // and mobile's account screen gains those links in a later slice.
        GoRoute(path: '/terms', builder: (_, _) => const LegalView(document: LegalDocument.terms)),
        GoRoute(path: '/privacy', builder: (_, _) => const LegalView(document: LegalDocument.privacy)),
        GoRoute(path: '/cookies', builder: (_, _) => const LegalView(document: LegalDocument.cookie)),
        GoRoute(path: '/refund', builder: (_, _) => const LegalView(document: LegalDocument.refund)),
        GoRoute(path: '/help', builder: (_, _) => const HelpView()),
      ],
    );

final GoRouter appRouter = createAppRouter();

/// The flight search for the trip being planned — where it flies from and to, the first night,
/// and the party — as V2's search link names it.
String _flightSearchFromStore() {
  final s = tripSearchStore;
  return FlightSearchQuery(
    origin: s.originCode,
    destination: s.airportCode,
    departure: isoDate(s.checkIn),
    returnDate: s.flightReturn == null ? null : isoDate(s.flightReturn!),
    adults: s.adults < 1 ? 1 : s.adults,
    children: s.children,
  ).toLocation();
}

/// The moment between a stored session being restored and the server saying what that account
/// still owes.
///
/// A spinner while the answer is coming, and a way out when it does not. That second part is
/// not decoration: the gate holds on an unknown status, so without it a request that fails —
/// an expired token, a dropped connection, an API that is not answering — leaves the app
/// spinning on this screen with no route to anywhere, which is exactly what it did the first
/// time it ran on a handset.
class _StartingView extends StatefulWidget {
  const _StartingView();

  @override
  State<_StartingView> createState() => _StartingViewState();
}

class _StartingViewState extends State<_StartingView> {
  /// White in both themes, and the same white `@color/splash_background` paints the Android
  /// launch window and `windowSplashScreenBackground` the Android 12 one.
  ///
  /// The brand marks are drawn dark-on-light anyway, and the app opens light whatever the
  /// handset is set to (ADR-0037), so one background is the honest answer rather than a
  /// compromise.
  static const _ground = Color(0xFFFFFFFF);

  @override
  void initState() {
    super.initState();
    // Already held — [splashHold] starts that way, because every launch begins here. This
    // is for the second mount: nothing routes back to the splash today, but a screen that
    // silently stopped holding the door the second time it was shown would be a nasty thing
    // to debug. Deferred past the frame because notifying the router mid-build is an error.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) splashHold.value = true;
    });
  }

  @override
  void dispose() {
    // Every way out of this screen clears the hold. This is the one that catches the cases
    // nobody thought of — the gate must never be left holding a door for a screen that is
    // no longer there. Deferred for the same reason: this runs while the tree is being
    // taken apart, and the router cannot be told to rebuild in the middle of that.
    WidgetsBinding.instance.addPostFrameCallback((_) => splashHold.value = false);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: _ground,
      body: ListenableBuilder(
        listenable: Listenable.merge([appStartup, authStore, onboardingStore]),
        builder: (context, _) {
          final stuck = appStartup.failed || onboardingStore.failed;

          if (stuck) {
            // Nothing is going to finish, so nothing is going to clear the hold. Let it go
            // here: the screen below offers a way out, and a screen offering a way out must
            // not also be the reason the way out is shut. Setting a [ValueNotifier] to the
            // value it already holds does not notify, so repeating this on every rebuild
            // while stuck costs nothing.
            WidgetsBinding.instance.addPostFrameCallback((_) => splashHold.value = false);

            return SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: _stuck(context, t),
                  ),
                ),
              ),
            );
          }

          // The logo, moving.
          //
          // This screen held a bare spinner, because an earlier attempt drew the mark here
          // static at 108dp to match the launch window and it read as the logo twice — the
          // first pass soft and large from the system's own zoom, the second sharp and
          // small — rather than as one continuous frame. That reasoning was about a still
          // image, and it was right about one: two stills of the same mark at two sizes are
          // a repeat, and the way to stop a logo appearing twice is to draw it once.
          //
          // A mark that assembles is not the same object. The launch window hands over an
          // icon on white, and what happens next is motion rather than a second portrait of
          // it, so there is nothing for the eye to read as a repeat. It also gives the one
          // thing the spinner could not: the wait now says whose app is being waited for.
          //
          // It leaves on its own clock, not on the gate's — see `splashHold`.
          return AgoLogoMotion(
            ready: splashIsFinished(),
            onDone: () => splashHold.value = false,
            semanticLabel: t.common_loadingPage,
          );
        },
      ),
    );
  }

  /// Shown when the thing being waited for is not going to arrive.
  ///
  /// Not decoration: the gate holds on an unknown status and on an unfinished start, so
  /// without this a request that fails — an expired token, a dropped connection, an API that
  /// is not answering — leaves the app on a logo with no route to anywhere, which is exactly
  /// what it did the first time it ran on a handset.
  List<Widget> _stuck(BuildContext context, AppLocalizations t) {
    final busy = appStartup.failed ? false : onboardingStore.isLoading;

    return [
      Icon(
        Icons.cloud_off_rounded,
        size: 40,
        color: Theme.of(context).colorScheme.outline,
      ),
      const SizedBox(height: 16),
      Text(t.errors_generic, textAlign: TextAlign.center),
      const SizedBox(height: 24),
      FilledButton(
        // Whichever phase failed is the one to run again. Startup first: until it finishes
        // there is no session for the onboarding question to be about.
        onPressed: busy
            ? null
            : (appStartup.failed ? appStartup.run : onboardingStore.load),
        child: Text(t.auth_tryAgain),
      ),
      // The escape hatch for the case retrying cannot fix: a session this device still holds
      // that the server will no longer accept. Signing out puts them back at the sign-in
      // screen, which is a place they can act from.
      TextButton(
        onPressed: busy ? null : authStore.logout,
        child: Text(t.nav_signOut),
      ),
    ];
 }
}

/// The app shell: a shared header, the current branch, and V2's bottom bar.
///
/// The bar is Home · Trips · Settings, which is V2's exactly (#36). It used to be four
/// labelled tabs plus a centre globe into the native map; V2 has neither, so both are gone.
///
/// Three consequences worth stating, because each looks like an omission:
///
///  * **No pull to refresh.** V2 offers none, and its query layer holds data for 60 seconds
///    with refetch-on-focus switched off, so content refreshes when you navigate. Mobile now
///    matches rather than offering an affordance the web does not have — see **Design Parity**
///    in CONTEXT.md, which governs behaviour as well as appearance.
///  * **No map entry point.** `/map` still routes, so a deep link and the feature's own tests
///    still reach it, but nothing in the interface links there any more. ADR-0001 explains why
///    the code stays; do not delete it on the assumption it is dead.
///  * **Nothing hides the bar on checkout.** V2 has to, because its bar is global. Here
///    `/checkout` and `/flight-checkout` sit outside this shell and never had one.
class MainScaffoldShell extends StatefulWidget {
  const MainScaffoldShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  State<MainScaffoldShell> createState() => _MainScaffoldShellState();
}

class _MainScaffoldShellState extends State<MainScaffoldShell> {
  static const _homeBranch = 0;
  static const _tripsBranch = 4;

  bool _settingsOpen = false;

  /// The support launcher floats above every route and cannot see which Scaffold is under it,
  /// so the shell says that a bar is there and how tall it is. Routes outside the shell —
  /// `/hotels`, `/hotel/:id`, the checkouts — tear it down and the launcher drops to the edge.
  ///
  /// After the frame, never during it: the launcher's builder is an ancestor of this route, so
  /// writing to the notifier while the shell is being built or torn down would mark a widget
  /// dirty that has already been built this frame.
  static void _reportBar(double height) {
    WidgetsBinding.instance.addPostFrameCallback((_) => bottomBarHeight.value = height);
  }

  @override
  void initState() {
    super.initState();
    _reportBar(V2BottomNav.barHeight);
  }

  @override
  void dispose() {
    _reportBar(0);
    super.dispose();
  }

  void _goBranch(int branch) {
    final shell = widget.navigationShell;
    shell.goBranch(branch, initialLocation: branch == shell.currentIndex);
    // Arriving at a tab is what refreshes it now that the pull gesture is gone, and only if
    // what we hold is over a minute old — V2's staleTime, for the same reason.
    unawaited(refreshAppDataIfStale());
  }

  /// V2 shows the gear lit while its sheet is open, and falls back to Home for any route that
  /// is not one of the three. The branches reachable only by deep link do the same here.
  bool get _onHome => widget.navigationShell.currentIndex == _homeBranch;

  int get _activeIndex {
    if (_settingsOpen) return 2;
    return widget.navigationShell.currentIndex == _tripsBranch ? 1 : 0;
  }

  Future<void> _openSettings() async {
    setState(() => _settingsOpen = true);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      // V2 dims the page behind at 50%.
      barrierColor: const Color(0x80000000),
      builder: (_) => const _SettingsSheet(),
    );
    if (mounted) setState(() => _settingsOpen = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // On the landing only: the showcase runs under the bar as well as under the header, or
      // the photo stops short and leaves a strip of scaffold below it. Everywhere else the
      // body stays above the bar, which is what those screens were laid out against.
      extendBody: _onHome,
      // No header on any screen. The wordmark repeated what opening the app already said,
      // and Sign in and the profile button both led where the bar's Settings slot leads —
      // see **Already Here** in CONTEXT.md. On the landing it also covered the top of the
      // photograph the stage is built around.
      //
      // The page keeps its own top inset. That inset used to be spent on the header and
      // stripped from the page below it, so with the header gone a heading sat under the
      // status bar — the overlap #61 reports.
      body: widget.navigationShell,
      // Anchored for the first-run tour (#63). Draws nothing of its own.
      bottomNavigationBar: TipAnchor(
        id: TipAnchors.bottomBar,
        child: V2BottomNav(
          activeIndex: _activeIndex,
          settingsOpen: _settingsOpen,
          onHome: () => _goBranch(_homeBranch),
          onTrips: () => _goBranch(_tripsBranch),
          onSettings: _openSettings,
        ),
      ),
    );
  }
}

/// The sheet behind the gear.
///
/// V2's gear opens its account surface rather than linking to a settings page — "the sheet this
/// opens is already the account surface — it carries Account settings and sign in/out" — so
/// this shows the same surface mobile already has, without its own header, which the sheet
/// supplies. #46 replaces the contents with V2's account layout.
class _SettingsSheet extends StatelessWidget {
  const _SettingsSheet();

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      decoration: BoxDecoration(
        color: dark ? TwPalette.slate900 : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // The grab handle: 48 x 6, centred, with 12 above and below.
          Container(
            width: TwSpace.of(12),
            height: TwSpace.of(1.5),
            margin: EdgeInsets.symmetric(vertical: TwSpace.of(3)),
            decoration: BoxDecoration(
              color: dark ? TwPalette.slate800 : TwPalette.slate200,
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: TwSpace.of(6), vertical: TwSpace.of(2)),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: dark ? TwPalette.slate800 : TwPalette.slate100),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  AppLocalizations.of(context)!.common_settings,
                  style: TextStyle(
                    fontSize: TwText.lg.size,
                    height: TwText.lg.height,
                    fontWeight: FontWeight.w700,
                    color: dark ? Colors.white : TwPalette.slate900,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: AppLocalizations.of(context)!.common_closeSettings,
                  icon: Icon(LucideIcons.x, size: 20, color: TwPalette.slate500),
                ),
              ],
            ),
          ),
          // Support, as V2's settings panel carries it (app-v2#41): the phone's way in from the
          // bottom bar. The sheet closes first, since it sits where the panel opens.
          Padding(
            padding: EdgeInsets.fromLTRB(TwSpace.of(6), TwSpace.of(4), TwSpace.of(6), 0),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: const ValueKey('settings-support'),
                onPressed: () {
                  Navigator.of(context).pop();
                  supportChatStore.requestOpen();
                },
                icon: const Icon(LucideIcons.messageCircle, size: 16),
                label: Text(AppLocalizations.of(context)!.nav_support),
                style: OutlinedButton.styleFrom(
                  alignment: Alignment.centerLeft,
                  padding: EdgeInsets.symmetric(horizontal: TwSpace.of(4), vertical: TwSpace.of(3)),
                  foregroundColor: dark ? Colors.white : TwPalette.slate700,
                  side: BorderSide(color: dark ? TwPalette.slate800 : TwPalette.slate200),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                ),
              ),
            ),
          ),
          Flexible(
            child: ListenableBuilder(
              listenable: authStore,
              builder: (context, _) => ProfileView(
                embedded: true,
                isAuthenticated: authStore.isAuthenticated,
                userName: authStore.user?.fullName,
                userEmail: authStore.user?.email,
                onSignInTap: () {
                  Navigator.of(context).pop();
                  context.push('/login');
                },
                onRegisterTap: () {
                  Navigator.of(context).pop();
                  context.push('/register');
                },
                onSignOutTap: authStore.logout,
                onAccountTap: () {
                  Navigator.of(context).pop();
                  context.push('/account');
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
