/// The AirangGo "AGo" lockup, as five separately animatable pieces.
///
/// The storefront draws this logo as inline SVG so each letter can be moved on its own; the
/// wordmark PNGs in `assets/images/brand/` are one flat image and cannot be. These are the
/// same paths, in the same 606x250 space, so a part's position here is the position the
/// storefront gives it and the two stay in step by construction rather than by eye.
///
/// Only the light palette is here. The launch window, the splash and [AgoLogoMotion] are all
/// painted on `@color/splash_background`, which is white in day and night alike, and the app
/// opens light whatever the handset is set to (ADR-0037). A dark set would be four more
/// gradients that nothing can reach.
library;

/// The lockup's own coordinate space: everything below is written in it.
const double agoViewWidth = 606;
const double agoViewHeight = 250;

/// Where the plane's centre sits when the logo is at rest, in that space.
///
/// The mask in [agoLetterO] cuts its hole at the same point, so the notch and the plane that
/// sits in it cannot drift apart.
const double agoPlaneCentreX = 568;
const double agoPlaneCentreY = 207;

/// The plane's box, square, in the same space.
const double agoPlaneSize = 120;

const _box = 'xmlns="http://www.w3.org/2000/svg" viewBox="18 20 606 250"';

const _gradientA = '<linearGradient id="g" x1="0.1" y1="0.5" x2="0.95" y2="0.6">'
    '<stop offset="0" stop-color="#0050F5"/><stop offset="0.3" stop-color="#1F50EA"/>'
    '<stop offset="1" stop-color="#7950C4"/></linearGradient>';

const _gradientD = '<linearGradient id="g" x1="0" y1="0" x2="1" y2="0">'
    '<stop offset="0" stop-color="#00BEFF"/><stop offset="0.45" stop-color="#0078FF"/>'
    '<stop offset="1" stop-color="#0050F5"/></linearGradient>';

const _gradientGo = '<linearGradient id="g" x1="0.2" y1="0" x2="0.4" y2="1">'
    '<stop offset="0" stop-color="#00E1FF"/><stop offset="0.45" stop-color="#009BFF"/>'
    '<stop offset="1" stop-color="#0057D0"/></linearGradient>';

/// The plane's outline, about its own centre. Shared by the plane itself and by the hole it
/// is seated in, so one definition sets both.
const _planeOutline = 'M-49.4 -8.8L-24.0 1.7L-11.5 9.4L-20.6 24.6L1.1 17.1L17.1 29.3'
    'L50.1 -27.8Z';

const _pathA =
    'M18.4 236.7q-1.6-.8.3-3 1-1 2.3-2.9l1.5-1.9c1.4-1.7 2.8-3.5 3-4a31 31 0 0 1 3.3-4.3l1.2-1.7 '
    '5-6.9 1.3-1.6.9-1.2q.2-.7.9-1.4l1-1.3 5-6.5.7-1 1-1.5 1.5-2 1-1.3.5-.8 2-2.7 4.4-5.8 1.3-1.7 '
    '5.2-7.1 2.2-3 4-5.6q.7-.7 1.3-1.6a172 172 0 0 1 7.7-10.8l1-1.1 1.5-2.1 1.5-2.2a167 167 0 0 0 '
    '8.2-11.5l1-1.2 3-4.2 2-2.9 2.6-3.6 2-2.7c1.6-2 2.4-3 3.5-4.7a106 106 0 0 1 5.5-7.7l1-1.4 '
    '1.3-1.7 1.4-1.8 1-1.3 5.1-7.2a125 125 0 0 0 7.3-10l3-3.9a35 35 0 0 0 3.1-4.5 46 46 0 0 0 '
    '4-5.5l1.3-2a57 57 0 0 1 11.2-11.5l1.5-1 3.3-1.6 1.4-.6 1-.5q.7-.1 1.5-.5l1.2-.5 2.8-.6a54 54 '
    '0 0 1 10.6-1.9 232 232 0 0 1 26.8.7 25 25 0 0 1 4.8 1.1l1.8.7 1.4.6 1.4.8 1.5.9a21 21 0 0 1 '
    '4 3.6l1.2 1.6c.8 1 1.8 3 2.3 4.2l1.6 5 .4 1.7.4 1.2c0 .4.4 1.7.8 2.9l1 3.7.5 1.5.6 1.7.9 3 '
    '.6 2 .5 1.4 2.2 7.8 1.4 5.1q.2 1 .5 1.5l.6 2.2 1.5 4.7.3 1.3.5 1.3 1.8 6.1a74 74 0 0 1 2.1 '
    '8l.6 1.8 2.5 8.4 2 6.9 1.2 3.7 1.8 5.6 1.8 6.2.5 1.7 4.8 16 2.6 9.2a138 138 0 0 0 4.4 '
    '14.5l.6 2.2 1.2 4.2.5 1.7a136 136 0 0 0 3 10.3l1.1 4.4q.8 1.9-1 2.3c-2 .4-36.7 0-38.4-.5l-2-.5'
    'a26 26 0 0 1-12.6-8.5l-1-1.3a41 41 0 0 1-4.3-10.6 79 79 0 0 1-3.5-11.8q-.1-1-.4-1.4l-.6-2.1'
    '-1.4-4.8q0-.7-.3-1a77 77 0 0 1-2.5-9.4 7 7 0 0 0-1.1-2.9q-.6-.5-.2-.7.4-.4-.7-.5-.4.1.3-.5.7'
    '-.8 2.3-.7l2-.2 9.5-.5a190 190 0 0 1 30.4 1q3.3.3 1-.8l-1.5-1a8 8 0 0 0-2.8-2q-.8-.1-1.3-.4'
    'a41 41 0 0 0-7.5-3.8 41 41 0 0 0-5.8-3 41 41 0 0 0-8.1-3l-1.5-.4a46 46 0 0 1-6.6-1.8c-.5-.3'
    '-.8-.4-2.5-.6a40 40 0 0 1-7.3-1.4l-6.7-1.2q-.9-.6 0-.6 1.1 0 .5-.3-.3-.2 0-.5c.5-.5.5-.8 0'
    '-1.9l-.4-1.7q-.2-.8-.5-1.2l-.4-1.6-.7-2.4-.7-2.3-.4-1.7-.4-1.5-.7-2.4-1.2-4.1-.4-1.4a48 48 '
    '0 0 0-1.9-6.7l-.6-1.9-2-7a182 182 0 0 0-3.5-12.7l-.4-1.2c-.2-1.7-1.3-1.7-2.5 0l-4.5 6.5-1.3 '
    '1.9-2.5 3.7a115 115 0 0 1-6 8.4l-1.3 2-1.3 1.7-9.3 13.5-1.3 2-3.6 5.3-.6.8-.7 1q-1.2 1.3-3.2 '
    '4.4c-1.6 2.5-2 3.2-1.5 3.6q.3.1 0 .4t.6.3c.8 0-.3 1-1.4 1.4l-1.4.4-6.2 1.9-1.3.4-3.2 1-6 '
    '2.4-2.7 1-2.8 1.2-2.5 1.1A115 115 0 0 0 97 171c-1.6.6-2.2 1-3 1.5l-2.3 1.4a44 44 0 0 0-7 '
    '4.4l-2.3 1.6L78 183l-1.4 1.1-6.8 5a47 47 0 0 1-5 4.2l-2 1.6q-.6.3-1 .8t-1 .9l-1.9 1.7-4.2 4a'
    '292 292 0 0 0-16 16.4q-.9.6-1.7 1.6l-5.1 5.7-1.2.9-.7.7a28 28 0 0 1-4.5 4.6q-.4.7-1 1l-.8.9'
    '-.7.6q-1.1.7-1.5 1.4 0 .4-.6.3-.5 0-.7.3c-.1.3-1 .4-1.7 0';

const _pathD =
    'm21 236.9-.8-.1c-.7.2.7-2.1 1.5-2.6l1.5-1.3 1-1 2.9-2.9 2-2q.2-.5.8-1l1.1-.9 1-.9.9-1a59 59 '
    '0 0 1 7.2-7.8l3-3.2a292 292 0 0 1 27.6-25.4l13.2-9.3 2.5-1.7c2-1.3 3-2 4.4-2.7q1.7-.8 2.3-1.4'
    'c.8-.6 1.5-1 3-1.6l1.6-.7a115 115 0 0 1 20.5-9.4l2.4-.9c1-.4 2.5-.9 3.3-1l1.3-.5a41 41 0 0 1 '
    '6.1-1.8l1.5-.5q.7-.2 1.2-.7.7-.6.9-.4c.4.1 4.1-.4 5.3-.8a39 39 0 0 1 5.5-1.2l11-1.5a138 138 '
    '0 0 1 31.6.8q1 .7 2 .6l2.2.3 4.4.7q1.8.6 5.5 1c1.7.2 2 .3 2.5.7l1.4.5a93 93 0 0 1 8.4 2.3 41 '
    '41 0 0 1 7.9 3.2c.9.3 1.6.7 4.3 2.1l2.4 1.1c1.2.5 2.5 1.2 5 2.7l1.3.5a8 8 0 0 1 2.8 1.9q.8.7 '
    '1.6 1.1c3 1.6 1.8 2.6-2.6 2.2l-8.4-.6a214 214 0 0 0-32 .3c-1.1 0-1.6.2-2.3.8q-.6.6-1 .3c-.4'
    '-.1-2.6 0-4.5.4l-8.4 1-5.6 1a93 93 0 0 0-14 3.2L157 180l-1.2.4a49 49 0 0 0-8.3 2.7l-6.3 2.3'
    '-1.9.8c-.7.2-1.9.7-2.7 1.2l-3.7 1.6-8.3 4-4.5 2.6-3.2 1.8-1.7 1.1a147 147 0 0 0-22.3 16.7c'
    '-.3.5-1.5 1.9-2.4 2.7l-1.3 1.5-1.4 1.7a36 36 0 0 0-4 5l-.8 1.1-3.9 5-1.4 2q-.6.3-.7 1-.4 1'
    '-1.5 1.5c-.8.3-52.8.6-54.6.3';

const _pathG =
    'M976.1 231.3a152 152 0 0 1-35-4.7l-1.6-.5q-1-.1-2.6-.8l-5-2a43 43 0 0 1-8.7-5 42 42 0 0 1-6'
    '-4.3l-1.8-1.5a65 65 0 0 1-14.2-18.5l-.6-1.2-.5-1.2a35 35 0 0 1-2.4-5.5q-.3-.6-1.1-4l-1.3-5.3'
    '-.4-2.4-.6-4.7a68 68 0 0 1 .3-19.7 54 54 0 0 1 2.1-12l.6-1.8q0-.8.6-2.3l1.1-3.9.5-1.3q.1-.8'
    '.7-2l1-2.6.8-2 .7-1.7a41 41 0 0 1 3.7-7.8l1.5-2.7q.8-1.2 1.2-2.2.3-.9.8-1.5l1.1-1.8a70 70 0 '
    '0 1 7.3-10.2L920 92l1.7-2.1 1.1-1.3a57 57 0 0 1 5.1-5.3l2.7-2.5 2.5-2a33 33 0 0 1 5-4l1.6-1q'
    '.9-.3 1.3-.9l.9-.7c.2-.1 1-.5 1.5-1l6.1-3.5 1.6-1 2.6-1.3 3-1.4a126 126 0 0 1 17.8-6.5l2.3'
    '-.7 4.4-1.1 1.8-.4 7.6-1.3 7-.8 3.5-.2 4-.2a804 804 0 0 1 35 .2 260 260 0 0 0 21 .9l5 .3c9.5'
    '.3 10.6.4 15.2 1 3.8.5 5 .8 7.6 1.9l2.5 1c3.8 1.4 8 7.3 9 12.5a43 43 0 0 1-1 17.8l-.5 2-.3 2'
    'c-.3 2.9-.8 3-5.7 2l-4-.6-4-.7-2-.3c-3-.3-5.3-.5-6-.7l-3.7-.5-4.3-.5a56 56 0 0 0-8.2-.7l-8'
    '-.5c-3.1-.4-46-.5-47.5 0l-2.3.2a57 57 0 0 0-9.7 1.7 55 55 0 0 0-21 8.6c-3.8 2.6-5.8 4-7.5 '
    '5.6a65 65 0 0 0-19 33.4l-1.2 6.1a68 68 0 0 0-.3 17c1 4.7 1.3 6.4 1.6 7l.5 1.3a39 39 0 0 0 '
    '2.8 6q.2.6.7 1.1l.9 1.2c.6 1 2.3 2.8 3.7 4l2.1 1.9q.8.7 1.5 1l2.9 1.4a31 31 0 0 0 5.4 2.3l2 '
    '.6a38 38 0 0 0 9 1.8 389 389 0 0 0 41.4.4l5-.2c7.6-.4 7.2-.2 8-3.3l1-4.2a163 163 0 0 1 '
    '3.7-14.8l.5-2.1.5-2.7c.4-1.4.6-3.3.5-3.7-.4-1-.7-1-16.8-.8l-18.1.1c-6.3 0-6 .4-4.5-4.7l1.7'
    '-6.7 1.2-3.6.4-1c.3-1.3 2.9-6.6 3.6-7.3l1-1.3a29 29 0 0 1 7.3-6.5l1.3-.6a26 26 0 0 1 9.3-3c4'
    '-.4 66-.4 67 0s1.1 1.3.5 3.7l-.4 1.8a91 91 0 0 1-2.3 10.5 141 141 0 0 0-2.4 11.4 69 69 0 0 '
    '0-2.4 10l-.5 2.3-.8 4.2-.5 1.9-.8 3.1-1.7 6.7-1 4.3-.4 1.9-.6 2.7-.9 3.3-.3 1.5-.7 2.8-.9 '
    '3.7-.5 2.3-1.8 6.8c-2 6.5-7.9 12.6-14.9 15.1l-1.6.7-1.7.7q-1.2.2-1.6.5l-2 .3-2.8.4c-2.1.3'
    '-4.6.4-8.7.6l-11.3.5c-2.5.2-9 .5-11.5.5a450 450 0 0 1-40.6.8';

const _pathO =
    'M1153.5 230.2a117 117 0 0 1-15-1.6 46 46 0 0 1-11-3.2l-1.6-.6a93 93 0 0 1-12.4-6.8 39 39 0 0 '
    '1-12.8-17.3l-1.4-3.9a58 58 0 0 1-2-9.6 114 114 0 0 1 .5-19.1l.4-2 .7-4.2.4-1.7.7-2.6.6-2.3q'
    '.1-.8.5-1.5l.5-1.6a68 68 0 0 1 7.2-16.5 47 47 0 0 1 7-10.4l1.2-1.6a96 96 0 0 1 14.8-13.3l1.3'
    '-1 1.5-.8 2.7-1.5 2.3-1.2 1.3-.8 1-.6 5.1-2.1 1.8-.8a79 79 0 0 1 18.5-4.9c2.1-.3 4.2-.5 '
    '5.5-.8l3.8-.3 4-.2a135 135 0 0 1 34 2.7c.8 0 2 .3 2.6.6l2.3.6 1.6.6 1.2.5 2.1.9 4.6 2q.6.5 '
    '1.4.8l1.3.8 1.4 1a42 42 0 0 1 12.3 12.4l.7 1 .7 1.2.9 1.6a58 58 0 0 1 5 33.6 75 75 0 0 1-2.3 '
    '13q0 .9-.3 1.3l-.6 1.9-1.8 5.3-1.5 4.1-1.1 2.7q-.5 1.4-1 2l-.6 1.3a44 44 0 0 1-4.7 8l-.8 1.1'
    '-1 1.3-1 1.5-.8 1.3-1.2 1.6-1.4 1.5q-.6.9-2 2.1l-2.4 2.6-3 2.5-1.3 1.1c-3.7 3-3.4 2.7-5.3 4l'
    '-2 1.4-1.5 1c-.6.2-1.4.8-1.8 1l-1.7 1-1.2.5c-.6.4-4.7 2.1-6.5 2.8l-3.2 1.2-3.6 1.1-1.4.4-2 '
    '.5-4.8 1.3-1.2.3-2.2.3-4.7.9-3.6.3-4.3.4c-1.9.1-15 0-19.4-.1m20.6-31.2a53 53 0 0 0 8.6-1.2 '
    '27 27 0 0 0 5-1.6 49 49 0 0 0 11.2-7 32 32 0 0 0 5-5.6c.6-.7 2.2-3.3 3-4.7l.6-1.3 4-8.9a56 '
    '56 0 0 0 2.4-23.4c-1-3.9-1.7-6-2.7-7.4l-1.5-2a25 25 0 0 0-16.7-8.7c-2.9-.5-3.7-.6-8.9-.7a51 '
    '51 0 0 0-29.1 7.4 32 32 0 0 0-4.7 3.7l-.8.7q-.4.2-.6.7l-1.5 2a38 38 0 0 0-6.4 11.2l-.7 1.8-.7 '
    '1.8-1.7 6.2c-.2.4-.4 1.8-.6 3.2a46 46 0 0 0 .6 19.4q0 .8.6 1.5l.7 1.4c1.4 3.2 5.2 6.6 10.2 '
    '9.2 2.2 1.1 7.5 2 13.5 2.3z';

/// The "A".
const agoLetterA = '<svg $_box><defs>$_gradientA</defs>'
    '<path fill="url(#g)" fill-rule="evenodd" d="$_pathA"/></svg>';

/// The swoosh under the "A".
const agoLetterD = '<svg $_box><defs>$_gradientD</defs><path fill="url(#g)" d="$_pathD"/></svg>';

/// The "G".
const agoLetterG = '<svg $_box><defs>$_gradientGo</defs>'
    '<path fill="url(#g)" fill-rule="evenodd" transform="translate(-416.038 54.744) scale(0.75955)" '
    'd="$_pathG"/></svg>';

/// The "o", with the notch the plane sits in.
///
/// The hole is the plane's own outline stroked 12 wide, so the gap follows the wings rather
/// than boxing them, and it is cut at [agoPlaneCentreX]/[agoPlaneCentreY] — the point the
/// plane is seated at — so the two cannot come apart.
const agoLetterO = '<svg $_box><defs>$_gradientGo'
    '<mask id="cut" maskUnits="userSpaceOnUse" x="380" y="40" width="260" height="240">'
    '<path fill="#fff" d="M380 40h260v240h-260z"/>'
    '<path fill="#000" stroke="#000" stroke-width="12" stroke-linejoin="round" '
    'transform="translate($agoPlaneCentreX $agoPlaneCentreY)" d="$_planeOutline"/></mask></defs>'
    '<g mask="url(#cut)"><path fill="url(#g)" fill-rule="evenodd" transform="translate(-678 0)" '
    'd="$_pathO"/></g></svg>';

/// The same "o" whole, with no notch.
///
/// Hidden while the plane is seated and faded in behind it as the plane leaves, so the letter
/// is never left with a bite out of it.
const agoLetterOWhole = '<svg $_box><defs>$_gradientGo</defs>'
    '<path fill="url(#g)" fill-rule="evenodd" transform="translate(-678 0)" d="$_pathO"/></svg>';

/// The paper plane, drawn about its own centre.
const agoPlane = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="-60 -60 120 120">'
    '<defs><linearGradient id="w" x1="1" y1="0" x2="0.2" y2="1">'
    '<stop offset="0" stop-color="#0050F5"/><stop offset="1" stop-color="#00B4FF"/></linearGradient>'
    '<linearGradient id="b" x1="1" y1="0" x2="0.4" y2="1">'
    '<stop offset="0" stop-color="#0050F5"/><stop offset="1" stop-color="#00DCFF"/>'
    '</linearGradient></defs><g stroke-linejoin="round" stroke-width="1.6">'
    '<path fill="url(#w)" stroke="url(#w)" d="M-49.4 -8.8L-24.0 1.7L49.4 -29.0Z"/>'
    '<path fill="#0037C8" stroke="#0037C8" d="M-11.5 9.4L-20.6 24.6L1.1 17.1Z"/>'
    '<path fill="url(#b)" stroke="url(#b)" d="M-11.5 9.4L17.1 29.3L50.1 -27.8Z"/></g></svg>';
