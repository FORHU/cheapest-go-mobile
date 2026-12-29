import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cheapest_go_mobile/features/golf/api/golf_api.dart';
import 'package:cheapest_go_mobile/features/golf/components/golf_kit.dart';
import 'package:cheapest_go_mobile/features/golf/components/golf_trip_extras.dart';
import 'package:cheapest_go_mobile/features/golf/components/tee_time_picker.dart';
import 'package:cheapest_go_mobile/features/golf/lib/golf_rules.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/components/app_buttons.dart';
import 'package:cheapest_go_mobile/shared/components/skeleton.dart';
import 'package:cheapest_go_mobile/shared/components/ui_kit.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// `/golf/:slug`: one course, its tee times, and what to know before playing it. V2's
/// `golf-course-view.tsx`, in the same order: what a round costs and how booking works, the tee
/// times, the rest of the trip, then the course.
class GolfCourseView extends StatefulWidget {
    const GolfCourseView({required this.slug, required this.onAskTeam, this.date, this.players = 2, super.key});

    final String slug;
    final AskTeam onAskTeam;
    final String? date;
    final int players;

    @override
    State<GolfCourseView> createState() => _GolfCourseViewState();
}

class _GolfCourseViewState extends State<GolfCourseView> {
    Course? _course;
    bool _loading = true;
    bool _missing = false;
    late String? _date = widget.date;
    late int _players = widget.players;

    @override
    void initState() {
        super.initState();
        unawaited(_load());
    }

    Future<void> _load() async {
        setState(() => _loading = true);
        Course? course;
        var missing = false;
        try {
            course = await golfApi.course(widget.slug);
            missing = course == null;
        } on ApiError catch (e) {
            missing = e.status == 404;
        } catch (_) {
            // Said on the page.
        }
        if (!mounted) return;
        setState(() {
            _loading = false;
            _course = course;
            _missing = missing;
        });
    }

    void _back() => context.canPop() ? context.pop() : context.go('/golf');

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final course = _course;
        return Scaffold(
            body: SafeArea(
                bottom: false,
                child: Column(
                    children: [
                        GolfBar(title: course?.name ?? t.golf_eyebrow, onBack: _back),
                        Expanded(
                            child: ListView(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
                                children: _loading
                                    ? const [
                                        Skeleton(height: 220, borderRadius: 16),
                                        SizedBox(height: 14),
                                        Skeleton(height: 320, borderRadius: 16),
                                    ]
                                    : course == null
                                    ? [
                                        if (_missing)
                                            GolfState(
                                                title: t.golf_missingTitle,
                                                body: t.golf_missingBody,
                                                action: (t.golf_seeAll, () => context.go('/golf')),
                                            )
                                        else
                                            GolfState.failed(context, _load),
                                    ]
                                    : _page(t, course),
                            ),
                        ),
                    ],
                ),
            ),
        );
    }

    List<Widget> _page(AppLocalizations t, Course course) {
        final c = context.colors;
        final muted = TextStyle(fontSize: 13, height: 1.4, color: c.textMuted);
        final amenities = course.amenities.map((a) => _amenity(t, a)).nonNulls.toList();
        final paragraphs = course.description.split(RegExp(r'\n\s*\n')).map((p) => p.trim()).where((p) => p.isNotEmpty);
        return [
            _Photos(course: course),
            const SizedBox(height: 12),
            Text(
                [
                    course.place,
                    t.golf_holes(course.holes),
                    if (course.par != null) t.golf_par(course.par!),
                ].join(' · '),
                style: muted,
            ),
            const SizedBox(height: 14),
            _glance(t, course),
            if (course.bookable)
                TeeTimePicker(
                    course: course,
                    date: widget.date,
                    players: widget.players,
                    onAskTeam: widget.onAskTeam,
                    onSelection: (date, players) => setState(() {
                        _date = date;
                        _players = players;
                    }),
                    onBook: (id, {required players, required date}) => context.push(Uri(
                        path: '/golf/${course.slug}/book',
                        queryParameters: {'teeTime': id, 'players': '$players', 'date': date},
                    ).toString()),
                )
            else
                GolfPanel(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            if (course.greenFeeFrom != null) ...[
                                Text(
                                    t.golf_greenFeesFrom(formatMoney(course.greenFeeFrom!, course.currency)),
                                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: c.textPrimary),
                                ),
                                const SizedBox(height: 4),
                                Text(t.golf_guidePrice, style: muted),
                                const SizedBox(height: 14),
                            ],
                            AppGradientButton(
                                label: t.golf_askTeeTimes,
                                onPressed: () => widget.onAskTeam(counted(
                                    t.golf_teeTimes_requestDraft(_players, course.name, t.golf_teeTimes_anyDay),
                                    _players,
                                )),
                            ),
                            const SizedBox(height: 8),
                            Text(t.golf_askHint, textAlign: TextAlign.center, style: muted),
                        ],
                    ),
                ),
            GolfTripExtras(
                city: course.city,
                country: course.country,
                address: course.address,
                date: _date,
                players: _players,
            ),
            if (amenities.isNotEmpty)
                GolfPanel(
                    title: t.golf_amenitiesTitle,
                    child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                            for (final a in amenities)
                                Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                        color: c.surfaceMuted,
                                        borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(a, style: TextStyle(fontSize: 13, color: c.textSecondary)),
                                ),
                        ],
                    ),
                ),
            if (paragraphs.isNotEmpty)
                GolfPanel(
                    title: t.golf_aboutTitle,
                    child: Text(
                        paragraphs.join('\n\n'),
                        style: TextStyle(fontSize: 15, height: 1.55, color: c.textSecondary),
                    ),
                ),
            GolfPanel(
                title: t.golf_goodToKnow_title,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        for (final line in [
                            t.golf_goodToKnow_arrive,
                            t.golf_goodToKnow_dress,
                            t.golf_goodToKnow_extras,
                            t.golf_goodToKnow_reference,
                        ])
                            Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        Text('•  ', style: TextStyle(color: c.textMuted)),
                                        Expanded(child: Text(line, style: TextStyle(height: 1.4, color: c.textSecondary))),
                                    ],
                                ),
                            ),
                    ],
                ),
            ),
            if (course.address != null)
                GolfPanel(
                    title: t.golf_addressTitle,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                            Text(course.address!, style: TextStyle(height: 1.4, color: c.textSecondary)),
                            TextButton(
                                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                                onPressed: () => launchUrl(
                                    courseMapUri(course.name, course.address, course.city, course.country),
                                    mode: LaunchMode.externalApplication,
                                ),
                                child: Text(t.golf_openMap),
                            ),
                        ],
                    ),
                ),
            _faq(t, course),
        ];
    }

    /// What a round costs and how booking works, before the tee times.
    Widget _glance(AppLocalizations t, Course course) {
        final c = context.colors;
        final hours = course.freeCancelHours;
        final items = [
            if (course.greenFeeFrom != null)
                (
                    Icons.sell_outlined,
                    t.golf_greenFeesFrom(formatMoney(course.greenFeeFrom!, course.currency)),
                    t.golf_glance_perPlayer,
                ),
            if (hours > 0)
                (
                    Icons.undo_rounded,
                    hours % 24 == 0
                        ? counted(t.golf_glance_freeCancelDays(hours ~/ 24), hours ~/ 24)
                        : counted(t.golf_glance_freeCancelHours(hours), hours),
                    t.golf_glance_freeCancelLine,
                ),
            if (course.bookable) ...[
                (Icons.date_range_rounded, t.golf_glance_window(course.bookingWindowDays), t.golf_glance_windowLine),
                (Icons.credit_card_rounded, t.golf_glance_charged, t.golf_glance_chargedLine),
            ],
        ];
        if (items.isEmpty) return const SizedBox.shrink();
        return GolfPanel(
            child: Column(
                children: [
                    for (final (i, (icon, title, line)) in items.indexed) ...[
                        if (i > 0) const SizedBox(height: 12),
                        Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                                Icon(icon, size: 20, color: c.accent),
                                const SizedBox(width: 12),
                                Expanded(
                                    child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                            Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: c.textPrimary)),
                                            Text(line, style: TextStyle(fontSize: 13, color: c.textMuted)),
                                        ],
                                    ),
                                ),
                            ],
                        ),
                    ],
                ],
            ),
        );
    }

    Widget _faq(AppLocalizations t, Course course) {
        final c = context.colors;
        final hours = course.freeCancelHours;
        return GolfPanel(
            title: t.golf_faq_title,
            child: Column(
                children: [
                    for (final (question, answer) in [
                        (t.golf_faq_chargedQ, t.golf_faq_chargedA),
                        (
                            t.golf_faq_cancelQ,
                            hours > 0 ? counted(t.golf_faq_cancelA(hours), hours) : t.golf_faq_cancelNoneA,
                        ),
                        (t.golf_faq_groupQ, t.golf_faq_groupA),
                        (t.golf_faq_changeQ, t.golf_faq_changeA),
                    ])
                        Theme(
                            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                            child: ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                childrenPadding: const EdgeInsets.only(bottom: 12),
                                title: Text(question, style: TextStyle(fontWeight: FontWeight.w600, color: c.textPrimary)),
                                children: [Text(answer, style: TextStyle(height: 1.45, color: c.textSecondary))],
                            ),
                        ),
                ],
            ),
        );
    }

    static String? _amenity(AppLocalizations t, String code) => switch (code) {
        'caddie' => t.golf_amenities_caddie,
        'cart' => t.golf_amenities_cart,
        'driving_range' => t.golf_amenities_driving_range,
        'putting_green' => t.golf_amenities_putting_green,
        'clubhouse' => t.golf_amenities_clubhouse,
        'restaurant' => t.golf_amenities_restaurant,
        'club_rental' => t.golf_amenities_club_rental,
        'pro_shop' => t.golf_amenities_pro_shop,
        'lessons' => t.golf_amenities_lessons,
        'night_golf' => t.golf_amenities_night_golf,
        _ => null,
    };
}

/// The course's photographs, one at a time, with how many there are.
class _Photos extends StatefulWidget {
    const _Photos({required this.course});

    final Course course;

    @override
    State<_Photos> createState() => _PhotosState();
}

class _PhotosState extends State<_Photos> {
    int _at = 0;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final images = widget.course.images;
        if (images.isEmpty) return PhotoPlaceholder(label: widget.course.name, height: 200, golf: true);
        return SizedBox(
            height: 220,
            child: Stack(
                children: [
                    PageView(
                        onPageChanged: (i) => setState(() => _at = i),
                        children: [
                            for (final (i, image) in images.indexed)
                                PhotoPlaceholder(
                                    image: image,
                                    label: t.golf_photoAlt(widget.course.name, i + 1),
                                    radius: 16,
                                    golf: true,
                                ),
                        ],
                    ),
                    if (images.length > 1)
                        Positioned(
                            right: 12,
                            bottom: 12,
                            child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                    color: const Color(0x99000000),
                                    borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                    '${_at + 1} / ${images.length}',
                                    style: const TextStyle(fontSize: 12, color: Colors.white),
                                ),
                            ),
                        ),
                ],
            ),
        );
    }
}
