# Golf ships in the app, and is hidden in release builds

**Status:** accepted · 2026-12-01

The product decision and its reasoning are V2's: see
**ADR-0009, "Golf is built, and not sold in production"** in `cheapestgo-app-v2`. Golf is
finished and not ready to be sold, so a customer must not be able to reach it while the people
building it must be able to look at it on a real build. This records how that lands here, and
why it does not use the same mechanism.

**Derived from `AppEnvironment`, not from a flag of its own.**

`golfVisible` in `shared/flags/features.dart` is `appEnv != production`. A release build sets
`APP_ENV=production` in `.env.release`; a staging or development build does not. So golf is
present for everyone who should see it and absent for everyone who should not, with nothing to
configure and nothing to forget.

The web half reads `NEXT_PUBLIC_SHOW_GOLF` and treats unset as hidden, because a web
deployment is a thing somebody stands up by hand and a forgotten variable has to fail safe.
An app build is not: it is made by one of two commands, and which one already says whether
this is the build we sell. Asking the same question twice would be a second thing to get
wrong, and the one that gets forgotten would be the release.

Three surfaces close together, and they have to agree: the Golf segment on the landing, the
Golf half of Stay & Play, and the `/golf` route.

`/stay?tab=golf` is clamped to the hotels half as well. It is a real link that people and
notifications hold, and it arrives as `initialTab: 1` — without the clamp it would open the
golf half on a build showing no way to get there, with the switch gone and golf on screen
regardless.

## Considered and rejected

**`FlagKey` in `flags.dart`.** That store is for experiments that vary per person and can be
turned during a session. This varies per build and never per person. Putting it there would
invent state on the handset that can disagree with the binary it is running in.

**A `SHOW_GOLF` dart-define, mirroring the web.** Rejected as the second thing to forget. The
environment already answers it, and the failure mode of a missed define on a release build is
precisely the one this exists to prevent.

**Removing the feature from the build.** Rejected for the same reason as on the web: the code
is written and passing, and what is not ready is commercial. It also costs nothing to carry —
golf is a few screens, not a dependency.

**Disabling the segment rather than dropping it.** Rejected because a greyed-out Golf tab
advertises exactly what hiding it is meant to avoid, and invites a question support cannot
answer.
