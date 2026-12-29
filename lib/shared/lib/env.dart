// FAOS — Environment Configuration & Validation
//
// Mirrors `next-template-v1/src/shared/lib/env.ts` and `cheapest-go-mobile/lib/config.ts`.
// Uses compile-time `--dart-define` values with safe defaults for local/staging runs,
// and validates URL syntax on startup.

/// The storefront this build is. A build-time constant, as ADR-0005 requires: brand is chosen
/// when the APK is made, never at runtime, so there is no brand conditional to get wrong and no
/// way for one brand's failure to reach the other.
///
/// Most brand-bearing copy comes from the .arb files, which `tools/brand.dart` restates at sync
/// time. This covers what is NOT translated copy and so cannot be reached that way: the
/// task-switcher title, the name Stripe prints on its payment sheet, the AI chat's own name and
/// the settings footer.
///
/// The default is the brand this app ships as, matching `tools/brand.dart` and `android:label`.
/// It used to be `CheapestGo`, and because no env file sets `BRAND_NAME`, every one of those
/// surfaces said CheapestGo inside an app whose icon says AirangGo — the ARB rewrite could not
/// reach them. A CheapestGo build passes `--dart-define=BRAND_NAME=CheapestGo` and sets the
/// same name in `tools/brand.dart`.
const String brandName = String.fromEnvironment('BRAND_NAME', defaultValue: 'AirangGo');

/// The one currency this brand prices and charges in — its **Charge Currency** (ADR-0007).
/// KRW for AirangGo, USD for CheapestGo, mirroring the web's `NEXT_PUBLIC_DEFAULT_CURRENCY`
/// and api-v2, which already calls AirangGo Korea-locked.
///
/// Not a display preference: it is what the card is charged in, which is why the brand decides
/// it and a traveller is not asked. What a supplier quotes may be another currency entirely —
/// converting that for display is a separate thing and still happens.
const String brandCurrency = String.fromEnvironment('BRAND_CURRENCY', defaultValue: 'KRW');

/// The country this brand sells from — its **Market** (ADR-0007). Declared to hotel suppliers
/// as the guest's nationality, which they price against, so it is a commercial statement about
/// the storefront rather than a fact about whoever is holding the phone.
///
/// Not where the hotel is: that is the destination's country, and a search carries both.
const String brandMarket = String.fromEnvironment('BRAND_MARKET', defaultValue: 'KR');

/// The country code a checkout's phone box starts on: where most of the brand's customers are.
/// V2's `BrandProfile.defaultDialCode`. The traveller can pick another.
const String brandDialCode = brandMarket == 'KR' ? '+82' : '+63';

/// A mobile number as this brand's customers write one, for the fields that show an example.
const String brandPhoneExample = brandMarket == 'KR' ? '+821012345678' : '+639171234567';

/// Whether a traveller may change the language. A brand is locked to one (ADR-0007); this
/// opens the picker for builds made to be tested in.
///
/// Defaults to **locked**, so forgetting the flag ships correct behaviour rather than a control
/// that should not be there. It cannot be `kReleaseMode`: the APKs used for testing here are
/// release builds, so that would leave the picker in every one of them.
const bool kAllowLanguageSwitch = bool.fromEnvironment('ALLOW_LANGUAGE_SWITCH');

/// Where travel data comes from: `mock` is the catalogue compiled into the app, `api` is
/// api-v2. Switched by `--dart-define=CATALOG=mock|api`. See ADR-0003.
const String kCatalogMode = String.fromEnvironment(
  'CATALOG',
  defaultValue: 'mock',
);

/// Whether auth is answered on the device instead of by the server: a demo user signs in and
/// nothing calls `/api/v2/auth`. Overridable with `--dart-define=MOCK_AUTH=`.
///
/// Here rather than in the auth feature, where it used to live, because it is not only auth's
/// business: anything that asks the server about *the signed-in account* is asking about an
/// account the server has never heard of, and has to know that. Feature isolation means
/// `features/onboarding` cannot read a constant out of `features/auth`, so the one fact both
/// need lives in the one place both may import.
///
/// It follows the catalogue rather than defaulting to true on its own, because mock auth and
/// a real API is a build that cannot work and nothing stopped anyone making one. `.env.devapi`
/// sets `CATALOG=api` and says nothing about auth, so every QA build signed a demo user in on
/// the handset and then asked dev about them: no token was ever stored, Trips reported
/// "sign in required" to somebody who just had, and hotel and flight checkout both died on a
/// 401 after the traveller had filled the whole form in. Three bug reports, one missing flag.
///
/// Mocking one and not the other is still reachable — pass `MOCK_AUTH` explicitly — but it is
/// now something you have to ask for rather than something you get by forgetting.
const bool kMockAuth = bool.fromEnvironment(
  'MOCK_AUTH',
  defaultValue: kCatalogMode == 'mock',
);

/// What share of client errors this build reports, 0–100. `--dart-define=CLIENT_EVENT_SAMPLE=10`.
///
/// It was a hardcoded 10%, which is a sensible figure for a busy app and the wrong one for
/// this one. With closed testing the app reports only failures, and only one every five
/// seconds, so nine in ten of the few that happened were thrown away on the handset and the
/// staff console showed nothing — which read as the app not being connected at all.
///
/// 100 is a default to revisit, not a principle. The ceiling that matters is the server's:
/// `/api/v2/client-events` allows 30 requests a minute per address, and the five-second gate
/// in `ClientEvents.report` caps one device at twelve, so a device reporting everything still
/// sits inside it. Lower this before a general release rather than after.
const int _clientEventSample = int.fromEnvironment(
  'CLIENT_EVENT_SAMPLE',
  defaultValue: 100,
);

/// Clamped, so a typo in a `--dart-define` cannot silently switch reporting off: a negative
/// value would otherwise compare as never-sampled and look exactly like the bug above.
final int kClientEventSamplePercent = _clientEventSample.clamp(0, 100);

enum AppEnvironment {
  development,
  staging,
  production,
}

class EnvConfig {
  const EnvConfig({
    required this.webApiUrl,
    required this.siteUrl,
    required this.mobileApiKey,
    required this.mapboxToken,
    required this.stripePublishableKey,
    required this.googleServerClientId,
    required this.appEnv,
    required this.appVersion,
  });

  final String webApiUrl;
  final String siteUrl;
  final String mobileApiKey;
  final String mapboxToken;
  final String stripePublishableKey;

  /// The **web** OAuth client id, which is what a native Google sign-in audiences its ID
  /// token to. Not the Android client: that one is matched by package name and signature.
  final String googleServerClientId;
  final AppEnvironment appEnv;
  final String appVersion;

  static EnvConfig fromEnvironment() {
    const rawApiUrl = String.fromEnvironment(
      'API_URL',
      defaultValue: String.fromEnvironment(
        'EXPO_PUBLIC_WEB_API_URL',
        defaultValue: 'https://cheapestgo.com',
      ),
    );
    // Falls back to the API's own host, never to a brand name written here.
    //
    // It used to default to `https://cheapestgo.com`, which meant the AirangGo release — whose
    // `API_URL` is `https://airanggo.com` — sent anyone tapping "delete account" to a
    // CheapestGo page, the one address Play's Data safety form says it will not be. Nothing
    // set `SITE_URL`: not the env files, and not `deploy-prod.yml`, which composes its own
    // `env.json` and never carried the key. Setting it in one more place would have left the
    // same trap for the next brand, so the default now follows whatever backend the build was
    // pointed at, and the two cannot drift apart without somebody saying so.
    const rawSiteUrl = String.fromEnvironment(
      'SITE_URL',
      defaultValue: String.fromEnvironment(
        'EXPO_PUBLIC_SITE_URL',
        defaultValue: rawApiUrl,
      ),
    );
    const mobileApiKey = String.fromEnvironment(
      'MOBILE_API_KEY',
      defaultValue: String.fromEnvironment('EXPO_PUBLIC_MOBILE_API_KEY'),
    );
    const mapboxToken = String.fromEnvironment(
      'MAPBOX_TOKEN',
      defaultValue: String.fromEnvironment('EXPO_PUBLIC_MAPBOX_TOKEN'),
    );
    const stripePublishableKey = String.fromEnvironment(
      'STRIPE_PUBLISHABLE_KEY',
      defaultValue: String.fromEnvironment(
        'EXPO_PUBLIC_STRIPE_PUBLISHABLE_KEY',
      ),
    );
    // The web OAuth client id. Native Google sign-in is off without it, rather than failing
    // at the moment somebody taps the button.
    const googleServerClientId = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
    const rawAppEnv = String.fromEnvironment(
      'APP_ENV',
      defaultValue: 'development',
    );

    final parsedApiUri = Uri.tryParse(rawApiUrl);
    if (parsedApiUri == null || !parsedApiUri.hasScheme) {
      throw StateError(
        'Invalid EXPO_PUBLIC_WEB_API_URL "$rawApiUrl". Must be a valid URL.',
      );
    }

    final cleanApiUrl = rawApiUrl.endsWith('/')
        ? rawApiUrl.substring(0, rawApiUrl.length - 1)
        : rawApiUrl;

    final appEnv = switch (rawAppEnv) {
      'production' => AppEnvironment.production,
      'staging' => AppEnvironment.staging,
      _ => AppEnvironment.development,
    };

    return EnvConfig(
      webApiUrl: cleanApiUrl,
      siteUrl: rawSiteUrl,
      mobileApiKey: mobileApiKey,
      mapboxToken: mapboxToken,
      stripePublishableKey: stripePublishableKey,
      googleServerClientId: googleServerClientId,
      appEnv: appEnv,
      appVersion: '1.0.0',
    );
  }
}

final EnvConfig env = EnvConfig.fromEnvironment();
