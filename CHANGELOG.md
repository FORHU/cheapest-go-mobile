# Changelog

## [1.12.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.11.0...cheapest_go_mobile-v1.12.0) (2026-12-23)


### Features

* **account:** price alerts, saved flights, My Account tabs and Register parity ([424a846](https://github.com/FORHU/cheapest-go-mobile/commit/424a84679333cdcb320c48c3c1a9cbf8417d54e0))
* **checkout:** bring the hotel checkout and confirmation up to V2 ([12b4081](https://github.com/FORHU/cheapest-go-mobile/commit/12b408179fdf3e30d68e70c3d306185e79e97b7f))
* **discovery:** trip recommendations, deals page, destination pages ([560abda](https://github.com/FORHU/cheapest-go-mobile/commit/560abdaa78ddb5bdd7c9f66fe59e23ad24115b87))
* **search:** home airport, popular airports, tile prices, typed price filters, property FAQ ([ce1e039](https://github.com/FORHU/cheapest-go-mobile/commit/ce1e039de7601e28bc0e72bc80f61765996c780a))
* **trips:** cancel a stay or a flight from Trips, refund quoted first ([230f57f](https://github.com/FORHU/cheapest-go-mobile/commit/230f57fff3b79b69b362a0c09285204167bebc6e))


### Bug Fixes

* **home:** leave the "from" prices off the stay tiles ([b7922d6](https://github.com/FORHU/cheapest-go-mobile/commit/b7922d627b0acfcdbf976579778f378fb6a3a9f9))
* report every client failure, not one in ten ([07b0a75](https://github.com/FORHU/cheapest-go-mobile/commit/07b0a750cd4963888c9ec6379ffa2d6118407f42))
* report every client failure, not one in ten ([4a17d46](https://github.com/FORHU/cheapest-go-mobile/commit/4a17d46ff6966fd979bd0754c860be9c6abb815b))

## [1.11.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.10.0...cheapest_go_mobile-v1.11.0) (2026-12-17)


### Features

* **airanggo:** draw the mark on in neon before it fills ([b83052e](https://github.com/FORHU/cheapest-go-mobile/commit/b83052e8693545483355946ef8f91bfa495dc12a))
* **airanggo:** draw the mark on in neon before it fills ([1548afe](https://github.com/FORHU/cheapest-go-mobile/commit/1548afe95a2cdf12af56a8bc3a45350874a6b676))
* **airanggo:** open on the mark assembling, and hand over without a cut ([9fe5ea3](https://github.com/FORHU/cheapest-go-mobile/commit/9fe5ea3a0ec17d47a56adc0cc8430d7520979923))


### Bug Fixes

* **airanggo:** stop shrinking the launcher icon twice ([3e955b5](https://github.com/FORHU/cheapest-go-mobile/commit/3e955b506fccaa5a7bcf207295d83d97f6c0d7da))

## [1.10.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.9.0...cheapest_go_mobile-v1.10.0) (2026-12-07)


### Features

* add step search UI, hotel views, travel catalogs, and location stores ([4e5a91c](https://github.com/FORHU/cheapest-go-mobile/commit/4e5a91c8d23e704e39a3597c270e880d3830f187))
* add step search UI, hotel views, travel catalogs, and location stores ([bbbe885](https://github.com/FORHU/cheapest-go-mobile/commit/bbbe885b16a03e3a7b07038c142ac714bc39af46))


### Bug Fixes

* **hotels:** open the available named stay on the map ([ceeb653](https://github.com/FORHU/cheapest-go-mobile/commit/ceeb653b99b73137d70572ed5c2ef1f7004d796a))
* **mobile:** pin the web translations used by hotel availability ([23c6486](https://github.com/FORHU/cheapest-go-mobile/commit/23c6486629063cfbc52ba212da706be76178b8a6))

## [1.9.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.8.1...cheapest_go_mobile-v1.9.0) (2026-12-06)


### Features

* implement map stay card layer, painter, and associated components ([4043518](https://github.com/FORHU/cheapest-go-mobile/commit/404351832eb89f3d828874293009d40044ec7739))


### Bug Fixes

* **stays:** distinguish a failed hotel search from an empty result ([691b2b7](https://github.com/FORHU/cheapest-go-mobile/commit/691b2b750cf820cc7fd3a710d4c74ff7988e6998))

## [1.8.1](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.8.0...cheapest_go_mobile-v1.8.1) (2026-12-04)


### Bug Fixes

* **ci:** send only closed testing and above to Play as a draft ([1a0ede6](https://github.com/FORHU/cheapest-go-mobile/commit/1a0ede659ce54805a9ceb5780bb7c2e8b92e860f))
* **ci:** send only closed testing and above to Play as a draft ([2927f11](https://github.com/FORHU/cheapest-go-mobile/commit/2927f11aad8f649ff359a3ca7c50ebf8e5ea6645))
* **ci:** upload to Play as a draft release while the app is a draft ([40f5a56](https://github.com/FORHU/cheapest-go-mobile/commit/40f5a56bd5855127fb938b1940a3be23caa08aff))
* **map:** open a cluster that holds a duplicated coordinate ([bc42af7](https://github.com/FORHU/cheapest-go-mobile/commit/bc42af724cc7b4f96da78a9be3e85ef348f33bd6))
* **map:** open a cluster that holds a duplicated coordinate, and open it quickly ([0efcb41](https://github.com/FORHU/cheapest-go-mobile/commit/0efcb4116debd3392846fb323b3d5d2e8081358a))


### Performance Improvements

* **images:** cache photographs on disk, so a repeat view costs nothing ([3038c10](https://github.com/FORHU/cheapest-go-mobile/commit/3038c10b7d1fcb0d82126e4148e19c100fd26b8e))
* **map:** paint a redraw's pins together, not one after another ([91cb35d](https://github.com/FORHU/cheapest-go-mobile/commit/91cb35de4b922e50a199d3203249e64b9b9faffa))
* **stays:** read the search stream, so stays show in half a second not fifteen ([a778bd8](https://github.com/FORHU/cheapest-go-mobile/commit/a778bd8b2d2d5e6ffd712dd197df98ef9571fea1))
* **stays:** stream the search, and cache photographs on disk ([2bb8b2a](https://github.com/FORHU/cheapest-go-mobile/commit/2bb8b2a173d713e3a10e3ef10f069c55ddb4df92))

## [1.8.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.7.0...cheapest_go_mobile-v1.8.0) (2026-12-03)


### Features

* add environment configuration and validation module with tests ([d2a670f](https://github.com/FORHU/cheapest-go-mobile/commit/d2a670f28b8d5b5e4d98b9f000736d6cb222fcfa))
* add environment configuration and validation module with tests ([d5c0dc1](https://github.com/FORHU/cheapest-go-mobile/commit/d5c0dc15d1cbd3f37a9ae220bd46af955efca597))

## [1.7.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.6.0...cheapest_go_mobile-v1.7.0) (2026-12-03)


### Features

* add booking status view, l10n strings, and legal links card ([534aca5](https://github.com/FORHU/cheapest-go-mobile/commit/534aca59ad40cc9aef3db7603f7de994350ed41d))
* add booking status view, l10n strings, and legal links card ([89b82f3](https://github.com/FORHU/cheapest-go-mobile/commit/89b82f328cb7b6047a992c9c7311f8baa790c070))
* add hotel property hero component and related UI views ([f749c43](https://github.com/FORHU/cheapest-go-mobile/commit/f749c439366f2ec74ffb6f06529d060339617c2e))
* add hotel property hero component and related UI views ([9806dca](https://github.com/FORHU/cheapest-go-mobile/commit/9806dca106d0556359a388313d4258da1c96c48c))

## [1.6.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.5.0...cheapest_go_mobile-v1.6.0) (2026-12-02)


### Features

* add golf feature and hide in release builds via environment con… ([87355dc](https://github.com/FORHU/cheapest-go-mobile/commit/87355dc2bb6e5a8d28fd749de71b1bf3c548a587))
* add golf feature and hide in release builds via environment configuration ([522f045](https://github.com/FORHU/cheapest-go-mobile/commit/522f045d3d6efddf620c2c80d20e4f2446ddf1b0))
* add nearby explorer component and hotel detail/checkout views ([0b922d6](https://github.com/FORHU/cheapest-go-mobile/commit/0b922d66b308804f1c8612440a25772e47b00a26))
* add nearby explorer component and hotel detail/checkout views ([7bbd8f9](https://github.com/FORHU/cheapest-go-mobile/commit/7bbd8f95e40df0b7531b185493dd57a92dde2dd2))
* add support chat, tips overlay, and bottom bar chrome management ([7b596de](https://github.com/FORHU/cheapest-go-mobile/commit/7b596de6fb0060d4c8c70550e8c8060c48eda1a0))

## [1.5.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.4.0...cheapest_go_mobile-v1.5.0) (2026-12-01)


### Features

* implement hotel results view and associated travel catalog data layer ([eb57d23](https://github.com/FORHU/cheapest-go-mobile/commit/eb57d239a5ad5fe5e2fe17428155eb5d84365428))
* implement hotel results view and associated travel catalog data… ([85fe4ba](https://github.com/FORHU/cheapest-go-mobile/commit/85fe4bae2e492daffe27bf046f85055c82a2a338))


### Bug Fixes

* white quick-pick chips, launcher clearance, supplier timeout ([3cea42e](https://github.com/FORHU/cheapest-go-mobile/commit/3cea42e6d87fafeb9da746bb994ce3daeb5065a3))
* white quick-pick chips, launcher clearance, supplier timeout ([03d3d71](https://github.com/FORHU/cheapest-go-mobile/commit/03d3d718119526f537fd8549804a956b1cdde8c1))

## [1.4.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.3.0...cheapest_go_mobile-v1.4.0) (2026-11-27)


### Features

* add home step search components and destinations api ([a482820](https://github.com/FORHU/cheapest-go-mobile/commit/a482820b6ef4f2ca4bf904312d4c23e520838957))
* add home step search components and destinations api ([2012480](https://github.com/FORHU/cheapest-go-mobile/commit/201248030f5f899cbaeb528bb5337e62d7d8e3bb))
* add route picker and destinations api for flight search ([727a886](https://github.com/FORHU/cheapest-go-mobile/commit/727a8866f4d28926ff1e30892ac6bfd54aaf90df))

## [1.3.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.2.0...cheapest_go_mobile-v1.3.0) (2026-11-27)


### Features

* add step-by-step landing search component and associated unit t… ([694f34d](https://github.com/FORHU/cheapest-go-mobile/commit/694f34d58e8f39f869c83a7ce145de42252faf23))
* add step-by-step landing search component and associated unit tests ([5d6ea17](https://github.com/FORHU/cheapest-go-mobile/commit/5d6ea17d626125050f22e8da6f46cb71ea84a9f4))

## [1.2.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.1.0...cheapest_go_mobile-v1.2.0) (2026-11-26)


### Features

* implement multi-step search flow component and destination sele… ([61d00f8](https://github.com/FORHU/cheapest-go-mobile/commit/61d00f8bf1dd8741ea3660f791606cad2425155f))

## [1.1.0](https://github.com/FORHU/cheapest-go-mobile/compare/cheapest_go_mobile-v1.0.0...cheapest_go_mobile-v1.1.0) (2026-11-26)


### Features

* add airport hub and login views with localization and components ([33e7b21](https://github.com/FORHU/cheapest-go-mobile/commit/33e7b2122cf19c30a846a3cb6a57e29407dbb9c7))
* add airport hub view and related travel features, UI components, and localizations ([55f904b](https://github.com/FORHU/cheapest-go-mobile/commit/55f904b70b641c3f19336c5492b55d4537a3591b))
* add Android 12+ splash screen styles, app router, and splash layout test ([7fd5538](https://github.com/FORHU/cheapest-go-mobile/commit/7fd55383ff901a0bd56ef6feee6e7c28b283a18e))
* add Android build configuration and step-by-step search feature for home screen ([19e5d26](https://github.com/FORHU/cheapest-go-mobile/commit/19e5d26f03069b85bd1fb962b732ed5249a22965))
* add Android build configuration and step-by-step search feature… ([e827be0](https://github.com/FORHU/cheapest-go-mobile/commit/e827be015773e0ca6372d9a83b05e5dbc8191fa7))
* add Android CI deployment workflows and Gradle build configuration ([e2e038c](https://github.com/FORHU/cheapest-go-mobile/commit/e2e038c1073f9a66f45d1c6951568ca678ab5aac))
* add Android CI deployment workflows and Gradle build configuration ([cad7596](https://github.com/FORHU/cheapest-go-mobile/commit/cad759660ce6058a7c723bf9ed4b4ace71d4b584))
* add Android configuration and initial auth, flight, hotel, and map feature modules ([10967f2](https://github.com/FORHU/cheapest-go-mobile/commit/10967f2a500ecc4d8aa4793687cc550da8dfdf1d))
* add app router and hotel checkout view ([34b6aeb](https://github.com/FORHU/cheapest-go-mobile/commit/34b6aeb62f8e2204021987bec3d6b4fe8d40bd33))
* add app router, auth gate, startup flow, and native splash screens ([e0c3ba8](https://github.com/FORHU/cheapest-go-mobile/commit/e0c3ba8e3a5c088a505818a4e9bea1d14e3a0100))
* add app router, auth gate, startup flow, and native splash screens ([c676095](https://github.com/FORHU/cheapest-go-mobile/commit/c676095edbeb0edd2ef305ae1752da0ebd6d1ee0))
* add authentication feature and app router navigation ([aeead44](https://github.com/FORHU/cheapest-go-mobile/commit/aeead44d91db3f70fa0a70cc34f7122ab4274ac9))
* add booking API client ([c48c140](https://github.com/FORHU/cheapest-go-mobile/commit/c48c1402071a17c9ae55c468cceb43245bd46ee3))
* add booking API client ([8e2c5bc](https://github.com/FORHU/cheapest-go-mobile/commit/8e2c5bc576e5bf5a28f969cee6a0e14a26552b9b))
* add booking status feature with polling and UI updates ([320fdc3](https://github.com/FORHU/cheapest-go-mobile/commit/320fdc3b7222dc4f02415e25a049f3e2b78cc121))
* add booking status feature with polling and UI updates ([f563377](https://github.com/FORHU/cheapest-go-mobile/commit/f563377fa2fbcc421af174ce06419401f893d882))
* add branding assets and Logo component, and update app icon and splash screen configuration ([0057aa5](https://github.com/FORHU/cheapest-go-mobile/commit/0057aa56704f7afedfbd9a1fa96311e67f4aacc9))
* add centralized error router for API and platform exceptions ([e748a5d](https://github.com/FORHU/cheapest-go-mobile/commit/e748a5dc07da6e51ec9eca25c5a18c90c9d8cf77))
* add centralized error router for API and platform exceptions ([e41bb5f](https://github.com/FORHU/cheapest-go-mobile/commit/e41bb5fc636fd761453fac4dc8f6c0dc059269c9))
* add checkout views for flights and hotels, booking details, and error router ([0f8ef32](https://github.com/FORHU/cheapest-go-mobile/commit/0f8ef32578325b306d5677f0a4544986adf3fe53))
* add core app routing, authentication, and hotel checkout integration ([6a9d865](https://github.com/FORHU/cheapest-go-mobile/commit/6a9d865a224f7d1fa47ea656fd7cbe514a5bd424))
* add debug logging for room name and rates in RoomCard component ([004e59c](https://github.com/FORHU/cheapest-go-mobile/commit/004e59cf3b2975af16879425265d37d36e6c53bd))
* add design sync tool, CI workflow, and gitattributes ([f5e78de](https://github.com/FORHU/cheapest-go-mobile/commit/f5e78de3b081b26c12e7187985070af73013c3c9))
* add flight checkout screen with booking flow, seat/bag selection, and Stripe integration ([c796492](https://github.com/FORHU/cheapest-go-mobile/commit/c796492d01e13e6458ffccd7511887257f7049ee))
* add flight checkout screen with booking flow, seat/bag selection, and Stripe integration ([087cedb](https://github.com/FORHU/cheapest-go-mobile/commit/087cedb7847b1d10eea1f34347882f2123f42354))
* add GitHub Actions workflow for production Android releases ([fac1949](https://github.com/FORHU/cheapest-go-mobile/commit/fac19498325a3b44c8d9c9e9f535e26c707b55af))
* add GitHub Actions workflow for production Android releases ([a81cf51](https://github.com/FORHU/cheapest-go-mobile/commit/a81cf5169562943f992841b39f367955ebf23cd9))
* add GitHub Actions workflows for dev and production Android dep… ([44141b0](https://github.com/FORHU/cheapest-go-mobile/commit/44141b0ec8ba8f93db7b476bb9f158708e0cb9bb))
* add GitHub Actions workflows for dev and production Android deployments ([fb90765](https://github.com/FORHU/cheapest-go-mobile/commit/fb907656c082d4e85f9ba62b5817c034db95de72))
* add hotel image resolver ([c48c140](https://github.com/FORHU/cheapest-go-mobile/commit/c48c1402071a17c9ae55c468cceb43245bd46ee3))
* add hotel image resolver ([8e2c5bc](https://github.com/FORHU/cheapest-go-mobile/commit/8e2c5bc576e5bf5a28f969cee6a0e14a26552b9b))
* add invoice and travel document views with PDF generation ([0b5e5ec](https://github.com/FORHU/cheapest-go-mobile/commit/0b5e5eca7c9e90bdd7ececb965a9fa5ba3b779be))
* add legal and help screens with router integration ([985e185](https://github.com/FORHU/cheapest-go-mobile/commit/985e1859504c7be6e82dcb8f0c4368f2b2d8050a))
* add localization ARB files for English, Japanese, Korean, and Chinese ([aeecbc9](https://github.com/FORHU/cheapest-go-mobile/commit/aeecbc967b506f1644d0e477afb35949999831de))
* add localization support for multiple languages including Filipino, Indonesian, Japanese, Khmer, Korean, Lao, Malay, Burmese, Thai, Vietnamese, Traditional Chinese, and Simplified Chinese ([e078ff1](https://github.com/FORHU/cheapest-go-mobile/commit/e078ff1116f426d45d7320c7287530aa285dc47c))
* add mobile app foundation with design parity, auth gate, and tips system ([8486e50](https://github.com/FORHU/cheapest-go-mobile/commit/8486e5083b779437646093c4d363d39cdbcc7d9a))
* add mobile app foundation with design parity, auth gate, and tips system ([41f14d2](https://github.com/FORHU/cheapest-go-mobile/commit/41f14d28566453d7619dd61cabb09a9be8adba35))
* add production deployment GitHub Actions workflow for Google Play ([c3ea8e4](https://github.com/FORHU/cheapest-go-mobile/commit/c3ea8e400fa329d80ce97e6b03af3dd12b8fdcdd))
* add production deployment GitHub Actions workflow for Google Play ([46a1ceb](https://github.com/FORHU/cheapest-go-mobile/commit/46a1cebc4e59b6f4290ef667d9bfbaf0a2e09867))
* add production deployment GitHub Actions workflow for Google Play ([ef036a6](https://github.com/FORHU/cheapest-go-mobile/commit/ef036a6979ef06f883f69edf81079992c4b0abf2))
* add production deployment GitHub Actions workflow for Google Play ([d00273d](https://github.com/FORHU/cheapest-go-mobile/commit/d00273d32294da95205b70d41bd1bc9677fcb93d))
* add production deployment workflow and Android app configuration for AirangGo ([8b89ac6](https://github.com/FORHU/cheapest-go-mobile/commit/8b89ac6616f5af03f2b6ab80f37347456d8057ef))
* add production deployment workflow and Android app configuration for AirangGo ([330a371](https://github.com/FORHU/cheapest-go-mobile/commit/330a3711a352d7376da08f3d6c92fd5de7ca7c41))
* add production deployment workflow for Google Play ([7df5057](https://github.com/FORHU/cheapest-go-mobile/commit/7df5057c4e1c0e1ce07042a0a9e4d478dc8153e3))
* add production deployment workflow for Google Play ([ebe1295](https://github.com/FORHU/cheapest-go-mobile/commit/ebe1295a00e889054f537116167a3fe08206716d))
* add production deployment workflow for Google Play releases ([f38e47f](https://github.com/FORHU/cheapest-go-mobile/commit/f38e47f60fbb21c2e11806ccb9e3e02ff7fb7b47))
* add README.md with project overview, setup instructions, and app structure ([84dbf92](https://github.com/FORHU/cheapest-go-mobile/commit/84dbf92b7cc194246d794d45857b4deade5f3319))
* add README.md with project overview, setup instructions, and app structure ([c1c1a37](https://github.com/FORHU/cheapest-go-mobile/commit/c1c1a37c3f2134002655536ef8bf62e13ef705c3))
* add release-please workflow and configuration ([2254645](https://github.com/FORHU/cheapest-go-mobile/commit/2254645c88487772ea81d508a1b128603af5f00b))
* add release-please workflow and configuration ([e4565b5](https://github.com/FORHU/cheapest-go-mobile/commit/e4565b50ee574d0ff1b11f700ee49f6b3684b7bf))
* add reviewsFor method to ApiTravelCatalog for hotel reviews retrieval ([8eeba60](https://github.com/FORHU/cheapest-go-mobile/commit/8eeba609e9dea781788f42fa7a69699539a4a360))
* add staging workflow for type checking and Android build via EAS ([ae92c4b](https://github.com/FORHU/cheapest-go-mobile/commit/ae92c4bfe05fe51c273443e1d83bb9bebc0f48ca))
* add stay and play views, airport hubs, and travel booking components ([14d071c](https://github.com/FORHU/cheapest-go-mobile/commit/14d071cff83cb20c97c4d1675ed7f5d7437b8192))
* add Terms and Privacy links modal ([9af0bbc](https://github.com/FORHU/cheapest-go-mobile/commit/9af0bbcc5bfb5920e9b7724c7a11384f01ccc012))
* add user authentication and shared trips stores and components ([f911074](https://github.com/FORHU/cheapest-go-mobile/commit/f9110745cbe5db1df84aa582bb36cf3231d3fc61))
* added a map for the property map details and fixed UI bugs throught-out the app. ([428e22b](https://github.com/FORHU/cheapest-go-mobile/commit/428e22b6c97b0feefd035ca9676be56afb46e16a))
* **ai_chat:** implement AI chat feature with conversation history an… ([6f80352](https://github.com/FORHU/cheapest-go-mobile/commit/6f803520fd381810189432a39cb6a9b9ae4a7a19))
* **ai_chat:** implement AI chat feature with conversation history and messaging functionality ([4d8b77c](https://github.com/FORHU/cheapest-go-mobile/commit/4d8b77c2f2d7de89f6a554e25939a59c47922780))
* **app:** shared header and pull to refresh on every tab ([7c8430c](https://github.com/FORHU/cheapest-go-mobile/commit/7c8430ca35daa35bd926630a741ddfde0c78105c))
* **auth:** add registration, email verification, and password update screens ([9d08713](https://github.com/FORHU/cheapest-go-mobile/commit/9d087130e6e2ce9232eff49c5d641b16d719111d))
* **auth:** add registration, email verification, and password update screens ([b42a9f1](https://github.com/FORHU/cheapest-go-mobile/commit/b42a9f1f084cfcbc692b7d8edbf7b2334e0fc5c0))
* **auth:** default demo user in the mock build ([78fcbaf](https://github.com/FORHU/cheapest-go-mobile/commit/78fcbafb462cd904de5ef0917be8c02e14f99484))
* **catalog:** live hotel and flight search from cheapestgo-api-v2 (phase 1) ([3631831](https://github.com/FORHU/cheapest-go-mobile/commit/363183149a513c8cbd22917e18a8b3781b7b88c8))
* **catalog:** live hotel and flight search from cheapestgo-api-v2 with offline cache (closes [#22](https://github.com/FORHU/cheapest-go-mobile/issues/22)) ([f6fc549](https://github.com/FORHU/cheapest-go-mobile/commit/f6fc54913350b062b80ec8e40ceee6f53a6d2ac4))
* **checkout:** rate hold countdown timer, supplier price shift alerts, and fare revalidation ([ff5ff7c](https://github.com/FORHU/cheapest-go-mobile/commit/ff5ff7cc321caf77ab0e26c1ceeca4b16cec8fcd))
* **checkout:** rate hold countdown timer, supplier price shift alerts, and fare revalidation ([b73bcf8](https://github.com/FORHU/cheapest-go-mobile/commit/b73bcf8ab5484b98441de7451275aadba9da21ba)), closes [#31](https://github.com/FORHU/cheapest-go-mobile/issues/31)
* configure EAS build profiles and add CI/CD workflows for staging and production deployments ([9c35571](https://github.com/FORHU/cheapest-go-mobile/commit/9c355714a6694bb28f7bdb5e2af78ec56925112b))
* **core:** initialize flutter 3-tier FAOS architecture and shared kernel ([8675eb9](https://github.com/FORHU/cheapest-go-mobile/commit/8675eb998b9fe4cae34c3bf6a8503536700532e9))
* created onboarding screens ([2cbaa96](https://github.com/FORHU/cheapest-go-mobile/commit/2cbaa96b830d2d1d84439322bfa73918b459b077))
* created separate pages for profile tab ([fa06eaf](https://github.com/FORHU/cheapest-go-mobile/commit/fa06eafe037cf3ff3e215b30a6db29894c459a88))
* **currency:** add currency selection modal and integrate currency conversion functionality ([1a5e37e](https://github.com/FORHU/cheapest-go-mobile/commit/1a5e37e98844edce1cd7e554c6caf84be74517fa))
* **currency:** add currency selection modal and integrate currency conversion functionality ([a49367e](https://github.com/FORHU/cheapest-go-mobile/commit/a49367e8b6043d6ddef5cb70dddb79f794f7fc48))
* default to light and never follow the handset ([58c1f3b](https://github.com/FORHU/cheapest-go-mobile/commit/58c1f3b5ec8a95af4c2b2f1fbae60ca675881cf9)), closes [#37](https://github.com/FORHU/cheapest-go-mobile/issues/37)
* **design:** implement minimalist design tokens, frosted glass cards, and bezier globe nav ([db585c1](https://github.com/FORHU/cheapest-go-mobile/commit/db585c18de15addeecb78e30f7c121a81fc07e8e))
* enhance checkout process with user profile integration and room substitution handling ([82c46a4](https://github.com/FORHU/cheapest-go-mobile/commit/82c46a42274b5af74771ff1c69a45c6a3bea87d2))
* enhance flight checkout form with address validation and airport data retrieval; and event patch polyfill ([7f062ce](https://github.com/FORHU/cheapest-go-mobile/commit/7f062ce589c957fa2afca2f54e7b36fdb11c4854))
* enhance hotel details and search screens with currency conversion and sharing functionality ([00fa205](https://github.com/FORHU/cheapest-go-mobile/commit/00fa20577cc359a3f5495c2707b6a865e1b33182))
* enhance hotel details and search screens with currency conversion and sharing functionality ([cfcd5a9](https://github.com/FORHU/cheapest-go-mobile/commit/cfcd5a9f25c6ae6ef5301023a04b8718022e638f))
* enhance HotelSearchModal with step progress indicator and refactor SearchModal to use ModalHeader. ([723d571](https://github.com/FORHU/cheapest-go-mobile/commit/723d5719acc6eb1263fad60d6d735bf568c572f4))
* enhance HotelSearchModal with step progress indicator and refactor SearchModal to use ModalHeader. ([4580f47](https://github.com/FORHU/cheapest-go-mobile/commit/4580f4733519941b72598a542ac246abe6b4991a))
* enhance localization and error handling ([08c30ae](https://github.com/FORHU/cheapest-go-mobile/commit/08c30ae061df6025406401bca12404c358e10fc7))
* enhance text handling in trip documents for better layout on small screens ([7bc2d33](https://github.com/FORHU/cheapest-go-mobile/commit/7bc2d33853ae3f07ab222ee64ce3c62d3a19ae96))
* fixedsaved hotel feature ([a40e834](https://github.com/FORHU/cheapest-go-mobile/commit/a40e834c49926b5ddb6ab4a126597c51de38c875))
* **flights:** one-way flight search, results and mock checkout in the v2 design ([4bd7aa6](https://github.com/FORHU/cheapest-go-mobile/commit/4bd7aa67942b62d0c53cd1622c905ed1c4f3873a))
* hide password validation ([28d9e59](https://github.com/FORHU/cheapest-go-mobile/commit/28d9e591375911939c2fb5fc1ae63e91409fa148))
* hide password validation ([1cbd5b6](https://github.com/FORHU/cheapest-go-mobile/commit/1cbd5b6f6551b87fe8cfd811988ed8ea94abd0ac))
* hotel search and results at parity ([bec171c](https://github.com/FORHU/cheapest-go-mobile/commit/bec171c198b21c96d1d7c5d9ecf2a39b30d319e6)), closes [#39](https://github.com/FORHU/cheapest-go-mobile/issues/39)
* implement app router, home view, trips view, and related components ([4b7687c](https://github.com/FORHU/cheapest-go-mobile/commit/4b7687cd9ed6e489dd4d78d15d974da65f00b99a))
* implement auth gate and onboarding flow with account requirement ADR ([b03e59a](https://github.com/FORHU/cheapest-go-mobile/commit/b03e59a31b99c96dd6c973953809db176dd66702))
* implement authentication store and related onboarding and home … ([80c7089](https://github.com/FORHU/cheapest-go-mobile/commit/80c7089c69328b703bca144c852b3f19dcecea88))
* implement authentication store and related onboarding and home features ([6397e03](https://github.com/FORHU/cheapest-go-mobile/commit/6397e0365a3936b0eb11e1b0b01edf2e87a20be1))
* implement authentication store and related views, components, a… ([fcd3555](https://github.com/FORHU/cheapest-go-mobile/commit/fcd35553f7fb557db9c324c04bdad22863e47502))
* implement authentication store and related views, components, and tests ([7738ef8](https://github.com/FORHU/cheapest-go-mobile/commit/7738ef80280cc96eecc047c35fc603a5d38c7557))
* implement checkout flow and Stripe integration for mobile app ([3bf6f08](https://github.com/FORHU/cheapest-go-mobile/commit/3bf6f08ab02bb63aed6e1dd50b34fda57a736de6))
* implement core search architecture, UI components, and initial data integration ([ea8a599](https://github.com/FORHU/cheapest-go-mobile/commit/ea8a599d50d50cac2ef5faa32f2e2bbcb55f2b33))
* implement flight checkout flow including passenger details, seat/bag selection, and payment integration ([e25ab4e](https://github.com/FORHU/cheapest-go-mobile/commit/e25ab4efc7e52cd219f5cd1905ecdae48d2d0b44))
* implement flight checkout screen with passenger details and payment integration ([ef084b9](https://github.com/FORHU/cheapest-go-mobile/commit/ef084b907345a74d35a9b7e9caa65c73a17cdcc9))
* implement hotel search results screen with map/list views, filtering, and sorting ([49455f2](https://github.com/FORHU/cheapest-go-mobile/commit/49455f2a6a7fcafdda0c4a581ed2498a7509e039))
* implement hotel search results view with map integration and API services ([63c8fd1](https://github.com/FORHU/cheapest-go-mobile/commit/63c8fd1b6ffbef6d6d08ed552cff170c5ce412ea))
* implement hotel search results view with map integration and API services ([b209c67](https://github.com/FORHU/cheapest-go-mobile/commit/b209c676e289edd814aea091bf5e91aa8c51b1d0))
* implement pagination for room listings, enhance hotel context glossary, and improve error handling in API responses ([a85ac1c](https://github.com/FORHU/cheapest-go-mobile/commit/a85ac1ce56c3b654823e0447ca07ea2d9586f39d))
* implement push notification support and mandatory version gating via ForceUpdateModal ([a80f3b3](https://github.com/FORHU/cheapest-go-mobile/commit/a80f3b3949efe35289be5a42c42caee12f22757d))
* implement push notification support and mandatory version gating via ForceUpdateModal ([8790219](https://github.com/FORHU/cheapest-go-mobile/commit/8790219133332fff26039ad838c071ec0da4a2bd))
* implement receipt download functionality for flight and hotel bookings ([b17cdfd](https://github.com/FORHU/cheapest-go-mobile/commit/b17cdfd3ff8d7c88709522d19232060db84cd9bc))
* implement Stripe payment gateway for checkout process ([bac1131](https://github.com/FORHU/cheapest-go-mobile/commit/bac113159a2db937c13d2ff7b62fe4f6d39eeed8))
* Implement support chat functionality with API integration ([808a1bd](https://github.com/FORHU/cheapest-go-mobile/commit/808a1bd2cdf57810f85d65bba5787fb57dd8fec2))
* Implement support chat functionality with API integration ([b01eb06](https://github.com/FORHU/cheapest-go-mobile/commit/b01eb06e561e7f8a72d7e23b42cfe2599882f448))
* implement travel API client ([c48c140](https://github.com/FORHU/cheapest-go-mobile/commit/c48c1402071a17c9ae55c468cceb43245bd46ee3))
* implement travel API client ([8e2c5bc](https://github.com/FORHU/cheapest-go-mobile/commit/8e2c5bc576e5bf5a28f969cee6a0e14a26552b9b))
* implement travel booking API client and flight checkout interface ([4fc4314](https://github.com/FORHU/cheapest-go-mobile/commit/4fc4314cea15082b86ad8e0890c8e4210d597c2a))
* implement travel booking API client and flight checkout interface ([0cf609e](https://github.com/FORHU/cheapest-go-mobile/commit/0cf609ebe0ee97b258953b253b4a1c57f43096ee))
* implement trips and bookings feature with api and mock sources ([338c85a](https://github.com/FORHU/cheapest-go-mobile/commit/338c85a123fcb9a6bbd809e1468340061ebf882d))
* implement TripsView screen for managing traveller bookings ([6edb6bc](https://github.com/FORHU/cheapest-go-mobile/commit/6edb6bcc4a130883cdf99e948f1bd06d231325db))
* implement user profile screen with settings and add trips management foundation ([9d8a239](https://github.com/FORHU/cheapest-go-mobile/commit/9d8a2392fc38293de72ffd999caf092cac50fea3))
* implement user profile screen with settings and add trips management foundation ([4f1eded](https://github.com/FORHU/cheapest-go-mobile/commit/4f1ededf7fd2191845439562360699c455c4c517))
* implement V2-aligned bottom navigation and routing structure ([f102d8b](https://github.com/FORHU/cheapest-go-mobile/commit/f102d8b13fd77a286f723c2411d00abd800f5ea6))
* initial language setup feature, register edit-profile and language screens ([6fad705](https://github.com/FORHU/cheapest-go-mobile/commit/6fad70516f7a153b1845b7fe2096645f9118f8a1))
* initial redesign authentication UI ([6b8d9a5](https://github.com/FORHU/cheapest-go-mobile/commit/6b8d9a594c02bad43bff17dfd3f0336c3f7ddbd2))
* initial redesign authentication UI ([5377bc3](https://github.com/FORHU/cheapest-go-mobile/commit/5377bc38daed77e53f345f871bcad18e70ea4936))
* initial Stripe integration ([49c6dd1](https://github.com/FORHU/cheapest-go-mobile/commit/49c6dd1f637899f215b2f588adea682713d712fe))
* initial Stripe integration ([0a1ecdc](https://github.com/FORHU/cheapest-go-mobile/commit/0a1ecdca62fffab2f5598b323c49abda403b9b8d))
* initialize mobile app structure with core features, routing, and assets ([23e2554](https://github.com/FORHU/cheapest-go-mobile/commit/23e2554d8952dc4826fb26f693cf3a17f3b87cfb))
* integrate Stripe payment processing for flight bookings and enhance checkout flow ([80b8874](https://github.com/FORHU/cheapest-go-mobile/commit/80b88745012deeaa8e790c8bf8081bec16bc1d4d))
* lock brand market and add flight and hotel UI components ([7344ba9](https://github.com/FORHU/cheapest-go-mobile/commit/7344ba9e4a3eb77f95de9876075c4836fb74de92))
* **map:** 2D/3D map toggle, airport hubs with hotels and golf, and in-flight live tracker ([e0ae58c](https://github.com/FORHU/cheapest-go-mobile/commit/e0ae58c2704fd1c9f1f2b1558799cb9ad4a01112))
* **map:** 2D/3D map toggle, airport hubs with hotels and golf, and live flight tracker ([c6e7157](https://github.com/FORHU/cheapest-go-mobile/commit/c6e715727095011ffa6284c74b107eef33ef4ec1))
* **map:** cluster hotels, golf and flights by group ([15639e6](https://github.com/FORHU/cheapest-go-mobile/commit/15639e64a8296c159fde7390a46e047ed2561285))
* **map:** enhance MapboxWebView with optimized hotel markers and dynamic camera behavior; add visible bounds tracking for price pills ([cf355d3](https://github.com/FORHU/cheapest-go-mobile/commit/cf355d387d674dac782c180541a036b8dc9d3de7))
* **map:** implement zoom-adaptive markers and spiderfying for overlapping places ([ec62ce0](https://github.com/FORHU/cheapest-go-mobile/commit/ec62ce0873fc8a0645402114e1c19a6fd470f93e))
* **map:** implement zoom-adaptive markers and spiderfying for overlapping places ([f1e7171](https://github.com/FORHU/cheapest-go-mobile/commit/f1e7171c3889d33a9228dcd670a4261e4b1d61b2))
* **map:** map v2 on the travel catalogue — app_v2 look, stays & golf pins, routes in, airport hub link ([4ea22d8](https://github.com/FORHU/cheapest-go-mobile/commit/4ea22d80863367b52587cc4c9023650c486f61cf))
* **map:** native Mapbox 3D globe and 2D engine, device capability checks, Light/Dark map styles, M3 auth/profile, and layout fixes ([3f9c8fd](https://github.com/FORHU/cheapest-go-mobile/commit/3f9c8fd968bed60fa708349caf927f5520eb03de))
* **map:** native Mapbox 3D globe and 2D engine, device capability checks, Light/Dark map styles, M3 auth/profile, and layout fixes (Closes [#10](https://github.com/FORHU/cheapest-go-mobile/issues/10)) ([d936012](https://github.com/FORHU/cheapest-go-mobile/commit/d936012e0f9dbd46c2be23ef11e21a634e52eb84))
* mirror V2's tokens and copy, and bring /about to parity ([e4349c6](https://github.com/FORHU/cheapest-go-mobile/commit/e4349c674f1dd91e837f68f73255d2681dc7c008))
* **mobile:** airport hub, golf and hotel booking screens on mock data ([eb1aa3e](https://github.com/FORHU/cheapest-go-mobile/commit/eb1aa3e41c944f36d8dc49217edab79d208fe15b))
* **mobile:** cluster hotels, golf and flights on the map ([c453f8e](https://github.com/FORHU/cheapest-go-mobile/commit/c453f8e00ab97319730275ab25d9d2bb6a3424f9))
* **mobile:** map v2 — app_v2 look, stays & golf pins, routes in, airport hub link ([63e634d](https://github.com/FORHU/cheapest-go-mobile/commit/63e634dac407a7b37f5e7a84e57dc1ad51fa6633))
* **mobile:** migrate cheapest-go-mobile to Flutter with 3-Tier FAOS architecture ([1874994](https://github.com/FORHU/cheapest-go-mobile/commit/187499485490d2605be2c208f5a1a34db5573f8e))
* **mobile:** shared header and pull to refresh on every tab ([d21897f](https://github.com/FORHU/cheapest-go-mobile/commit/d21897f216617b65e58e34ce47d2bb0e52c1ca29))
* **mobile:** track my booked flight on the map, offline in the air (mock data) ([6d6b171](https://github.com/FORHU/cheapest-go-mobile/commit/6d6b171d776158653a72ccb0dca8db0e1dc0e5b8))
* **mobile:** v2 redesign — airport hubs, golf, hotels and flights on mock data (app_v2 style, light/dark) ([2c6c2df](https://github.com/FORHU/cheapest-go-mobile/commit/2c6c2df745ad24fccd25bebfd460afbbb0794a93))
* **mock:** much richer mock catalogue ([39abe59](https://github.com/FORHU/cheapest-go-mobile/commit/39abe598c2b7fc63e037bdaa8b0aff2a884571a4))
* **mock:** real photos for hotels, rooms, golf and destinations ([2396a2d](https://github.com/FORHU/cheapest-go-mobile/commit/2396a2df0e7071d24a6d03d5a905c3ffbb551696))
* My Bookings reads what the server confirms ([4d82810](https://github.com/FORHU/cheapest-go-mobile/commit/4d8281010e6c33300e19931719a3a09eb6e55de2)), closes [#42](https://github.com/FORHU/cheapest-go-mobile/issues/42)
* **nav:** Stay & Play, Flights, globe, Trips, Profile ([654aa11](https://github.com/FORHU/cheapest-go-mobile/commit/654aa11c06a627987a036cfecc8931c6fe63a8f7))
* property page at parity ([8045f7d](https://github.com/FORHU/cheapest-go-mobile/commit/8045f7daea44a27b99b9e7f37102d499331eabd1))
* property page at parity ([c3c73dd](https://github.com/FORHU/cheapest-go-mobile/commit/c3c73ddd0247ba03bd828964b2844b1041d65103)), closes [#40](https://github.com/FORHU/cheapest-go-mobile/issues/40)
* Refactor app startup to integrate support chat functionality ([04b46c5](https://github.com/FORHU/cheapest-go-mobile/commit/04b46c5091580b96fb03014016a6ede97dd810e2))
* refactor landing sections to fetch data from Supabase and improve UI ([576c820](https://github.com/FORHU/cheapest-go-mobile/commit/576c820e20d46df36e04dc5dcab2f935818785a1))
* refactor landing sections to fetch data from Supabase and improve UI ([c617884](https://github.com/FORHU/cheapest-go-mobile/commit/c6178841fd0476a00299b8d06d4a54ae3b413ead))
* **saved:** implement saved hotels screen with dynamic data fetching and improved UI ([6bfc4e0](https://github.com/FORHU/cheapest-go-mobile/commit/6bfc4e01e9e562e632f08d6fd6bd6fa9f5abbbc8))
* **saved:** implement saved hotels screen with dynamic data fetching and improved UI ([b4130b1](https://github.com/FORHU/cheapest-go-mobile/commit/b4130b1adab90708fd05f8e110c2a34abdd42d77))
* **search:** implement geocoding for destination and improve map centering logic; add diagnostic logging for hotel filtering ([cf355d3](https://github.com/FORHU/cheapest-go-mobile/commit/cf355d387d674dac782c180541a036b8dc9d3de7))
* sign in with Google from the app ([849afb6](https://github.com/FORHU/cheapest-go-mobile/commit/849afb6c1001f4f16b97e284c0e35601fedf8247)), closes [#45](https://github.com/FORHU/cheapest-go-mobile/issues/45)
* sync profile saved/booking count; fetch profile session restore ([1d273ce](https://github.com/FORHU/cheapest-go-mobile/commit/1d273ce275380bbe6c6ee74c67b588a8b90c9892))
* **theme:** pair the mobile design with app_v2 ([77e4f8f](https://github.com/FORHU/cheapest-go-mobile/commit/77e4f8f55ccdb4e4fc3891bb472586b2af903347))
* **theme:** v1 light/dark tokens, mock travel catalog and shared stores ([e8e1d8f](https://github.com/FORHU/cheapest-go-mobile/commit/e8e1d8fe4678307d342b9fee5e66801a64eb6a90))
* **trips:** track my booked flight on the map, offline in the air (mock data) ([f00b178](https://github.com/FORHU/cheapest-go-mobile/commit/f00b17862905d81ad5c4026e531c73ec79f19727))
* update background colors to white and adjust flyTo animation duration in MapboxWebView; add logging for webSearchFlights function ([cd022a5](https://github.com/FORHU/cheapest-go-mobile/commit/cd022a54fb46b8b2f717bf2227bca97bf157560f))
* update background colors to white and adjust flyTo animation duration in MapboxWebView; add logging for webSearchFlights function ([7ffa8a0](https://github.com/FORHU/cheapest-go-mobile/commit/7ffa8a0beb80f4ac4f7525624f28a9cf61b60381))
* update expo-splash-screen dependency to version 56.0.10 ([13f62bc](https://github.com/FORHU/cheapest-go-mobile/commit/13f62bc1f33db0026cf2014b0ee73a59bab3a7ce))
* update expo-splash-screen dependency to version 56.0.10 ([2e8cde6](https://github.com/FORHU/cheapest-go-mobile/commit/2e8cde60853b87ec9cced0fd78f1a408d6d9f830))
* update hotel details and search functionality with enhanced error handling and new surcharge structure ([b476f30](https://github.com/FORHU/cheapest-go-mobile/commit/b476f3052fab5a15a7f191292ab619cfea2d5901))
* update hotel search and payment functionalities ([6e9e846](https://github.com/FORHU/cheapest-go-mobile/commit/6e9e8464eb99605a2711131b80ad3250f3957ca1))
* update hotel search and payment functionalities ([64f9fd4](https://github.com/FORHU/cheapest-go-mobile/commit/64f9fd4f14308ee05fa844bf84e830fdb328c2ac))
* update package dependencies and scripts for Expo 56 ([c48c140](https://github.com/FORHU/cheapest-go-mobile/commit/c48c1402071a17c9ae55c468cceb43245bd46ee3))
* update package dependencies and scripts for Expo 56 ([8e2c5bc](https://github.com/FORHU/cheapest-go-mobile/commit/8e2c5bc576e5bf5a28f969cee6a0e14a26552b9b))
* update package.json with new scripts and dependencies, remove unused polyfills and scratch files ([a2235f6](https://github.com/FORHU/cheapest-go-mobile/commit/a2235f6b0b62d98dbf5f8f0678d06bcf49a3436e))
* update package.json with new scripts and dependencies, remove unused polyfills and scratch files ([410a6f0](https://github.com/FORHU/cheapest-go-mobile/commit/410a6f00da8ec82e6b6b0163b3fcc3e326880e04))
* V2's landing as the Plain Journey ([b5540cb](https://github.com/FORHU/cheapest-go-mobile/commit/b5540cbeba513ecab05dde96cbc231d4b2caae73)), closes [#38](https://github.com/FORHU/cheapest-go-mobile/issues/38)
* **views:** implement explore, hotel search, flight booking, 3d globe map, and consolidated trips ([9c0c361](https://github.com/FORHU/cheapest-go-mobile/commit/9c0c3616d3723a806096e2b7e3a16d0de2997a93))


### Bug Fixes

* add DOMException polyfill for Hermes ([c48c140](https://github.com/FORHU/cheapest-go-mobile/commit/c48c1402071a17c9ae55c468cceb43245bd46ee3))
* add DOMException polyfill for Hermes ([8e2c5bc](https://github.com/FORHU/cheapest-go-mobile/commit/8e2c5bc576e5bf5a28f969cee6a0e14a26552b9b))
* **api:** ensure flight prices are displayed in pesos and handle unpriced offers ([40b87f7](https://github.com/FORHU/cheapest-go-mobile/commit/40b87f7a52dbe832160d63e5f91d2a5e2400350f))
* **api:** handle multiple airline data formats in flight segments ([2e72785](https://github.com/FORHU/cheapest-go-mobile/commit/2e72785af307a95701ff3a4e1ab6787af6303460))
* change password initial setup, full name prefetch on login ([e30b426](https://github.com/FORHU/cheapest-go-mobile/commit/e30b426e29f253844bf57688cacb01b731459bc9))
* enhanced header on change password screen ([a3af6da](https://github.com/FORHU/cheapest-go-mobile/commit/a3af6daae2ca28a3756e949409eb6f33802a7051))
* **flights:** a needs-review booking is said once, and one lands before its PNR ([9f0e0d6](https://github.com/FORHU/cheapest-go-mobile/commit/9f0e0d6b1908ff24d206346574ccf1b1a59a611b))
* fresh lockfile with all transitive deps (dot-case, no-case, lower-case) ([8c2ec79](https://github.com/FORHU/cheapest-go-mobile/commit/8c2ec79c45145280b25c6aefb6c045e3376f497a))
* import DarkTheme/DefaultTheme/ThemeProvider from expo-router ([c080616](https://github.com/FORHU/cheapest-go-mobile/commit/c0806168a164bb8f013c361f2b3d8e8174850d09))
* **map:** drop the local left unused when pin building moved into _buildPins ([128ae56](https://github.com/FORHU/cheapest-go-mobile/commit/128ae5617bcc81817f1be2a812aed271cdeea2f7))
* **map:** pause GPS and the tracker clock when the Map tab isn't showing ([aba0200](https://github.com/FORHU/cheapest-go-mobile/commit/aba0200ae574391511ca65fbdc0ecaa77fe71fd9))
* **map:** tapping hotels, golf and flights; a colour per kind; header on the map ([520e65c](https://github.com/FORHU/cheapest-go-mobile/commit/520e65c4695d99087281b0aeafff02b10a089968))
* **mobile:** drop the build environment from the Profile footer ([658751a](https://github.com/FORHU/cheapest-go-mobile/commit/658751ad23ec213b6933193b550eeb408a222029))
* **mobile:** map taps for hotels, golf and flights; pin colours; header on the map ([9202e39](https://github.com/FORHU/cheapest-go-mobile/commit/9202e391d2322f69d4376ffa32c20b1ffd009d06))
* **mobile:** pause GPS when the Map tab isn't showing ([dffa19b](https://github.com/FORHU/cheapest-go-mobile/commit/dffa19b8246b6ad31b5a61a9c6404f26fc52c777))
* **mobile:** presentation polish — release map crash, pickers, pins on land, demo tools ([6aac9e9](https://github.com/FORHU/cheapest-go-mobile/commit/6aac9e918a662f30f0d629f234b125e9207317f0))
* **mobile:** presentation polish — release map crash, pickers, pins on land, demo tools ([9c33dac](https://github.com/FORHU/cheapest-go-mobile/commit/9c33dac843dfaa2d9764262ebe624f499bb55399))
* **nav:** Home, Stay & Play, globe, Flights, Trips ([10b8cea](https://github.com/FORHU/cheapest-go-mobile/commit/10b8cea6d8aa40375cca47a65336d7ff0c68899e))
* prevent double disposal in BookingStatusPoller and enhance test cleanup ([5bc1772](https://github.com/FORHU/cheapest-go-mobile/commit/5bc1772d945042df6bc15cec2c2a7b9a377d649d))
* **profile:** drop the build environment from the version footer ([86088e2](https://github.com/FORHU/cheapest-go-mobile/commit/86088e246d76bc38f2507512f95e5a04d90fc645))
* regenerate package-lock.json to include SVG transformer packages ([6c7cc63](https://github.com/FORHU/cheapest-go-mobile/commit/6c7cc6364b622de285f5585b67303d719328ff74))
* resolve all ESLint errors from merge ([a1400ce](https://github.com/FORHU/cheapest-go-mobile/commit/a1400ce0f366ff7ded374d2ab2774319c31667b3))
* resolve all TypeScript errors after merge ([1522c65](https://github.com/FORHU/cheapest-go-mobile/commit/1522c652e3b3d54a2dccd5be1d76b4e854033983))
* saved hotels by userId prevents data leak ([32b5e32](https://github.com/FORHU/cheapest-go-mobile/commit/32b5e322e609b3518f990122a4280fc5a6104989))
* **search:** update dependency array in useEffect for localDestination state ([f81af81](https://github.com/FORHU/cheapest-go-mobile/commit/f81af814e3edf3c1ca354b09ffba99e644383b63))
* suppress TS2307 for @react-navigation/native transitive import ([c5f0113](https://github.com/FORHU/cheapest-go-mobile/commit/c5f01133033e9e000ba69fd19c42cdf75e0d2a26))
* **tips:** the card stays on screen ([087f5c2](https://github.com/FORHU/cheapest-go-mobile/commit/087f5c2874934be1f192f151adc5da617facc6ed))
* **ui:** eliminate RenderFlex horizontal overflows on hub sheet and button rows ([602c3ef](https://github.com/FORHU/cheapest-go-mobile/commit/602c3ef054883ec02040a959e871690c38fe1616))
