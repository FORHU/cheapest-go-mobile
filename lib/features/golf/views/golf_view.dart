import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cheapest_go_mobile/features/golf/api/golf_api.dart';
import 'package:cheapest_go_mobile/features/golf/components/golf_kit.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/components/skeleton.dart';
import 'package:cheapest_go_mobile/shared/components/ui_kit.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// `/golf`: every course on sale, optionally in one country. V2's `golf-list-view.tsx`.
///
/// Every course is api-v2's. The app used to hold demo courses of its own here, which looked
/// bookable and reached nobody.
class GolfView extends StatefulWidget {
    const GolfView({this.country, this.showBack = true, super.key});

    final String? country;

    /// False when shown inside a tab rather than opened as a page.
    final bool showBack;

    @override
    State<GolfView> createState() => _GolfViewState();
}

class _GolfViewState extends State<GolfView> {
    late String? _country = widget.country;
    CourseList? _list;
    bool _failed = false;
    int _run = 0;

    @override
    void initState() {
        super.initState();
        unawaited(_load());
    }

    Future<void> _load() async {
        final run = ++_run;
        setState(() {
            _failed = false;
            // The chips stay up while a country's courses are fetched.
            _list = _list == null ? null : CourseList(courses: const [], countries: _list!.countries);
            _loading = true;
        });
        CourseList? found;
        try {
            found = await golfApi.courses(country: _country);
        } catch (_) {
            // Said on the page.
        }
        if (!mounted || run != _run) return;
        setState(() {
            _loading = false;
            _failed = found == null;
            _list = found ?? _list;
        });
    }

    bool _loading = true;

    void _pick(String? country) {
        if (country == _country) return;
        _country = country;
        unawaited(_load());
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final countries = _list?.countries ?? const <String>[];
        final courses = _list?.courses ?? const <Course>[];
        return SafeArea(
            bottom: false,
            child: Column(
                children: [
                    GolfBar(
                        title: t.golf_title,
                        onBack: widget.showBack ? () => context.canPop() ? context.pop() : context.go('/') : null,
                    ),
                    Expanded(
                        child: RefreshIndicator(
                            onRefresh: _load,
                            child: ListView(
                                physics: const AlwaysScrollableScrollPhysics(),
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                                children: [
                                    if (courses.isNotEmpty)
                                        Text(
                                            counted(
                                                _country == null
                                                    ? t.golf_count(courses.length)
                                                    : t.golf_countIn(courses.length, _country!),
                                                courses.length,
                                            ),
                                            style: TextStyle(fontSize: 13, color: c.textMuted),
                                        ),
                                    if (countries.length > 1 || _country != null) ...[
                                        const SizedBox(height: 10),
                                        SingleChildScrollView(
                                            scrollDirection: Axis.horizontal,
                                            child: Row(
                                                children: [
                                                    for (final country in [null, ...countries])
                                                        Padding(
                                                            padding: const EdgeInsets.only(right: 8),
                                                            child: ChoiceChip(
                                                                label: Text(country ?? t.golf_allCountries),
                                                                selected: country == _country,
                                                                showCheckmark: false,
                                                                onSelected: (_) => _pick(country),
                                                            ),
                                                        ),
                                                ],
                                            ),
                                        ),
                                    ],
                                    const SizedBox(height: 14),
                                    if (_loading)
                                        for (var i = 0; i < 3; i++)
                                            const Padding(
                                                padding: EdgeInsets.only(bottom: 14),
                                                child: Skeleton(height: 230, borderRadius: 16),
                                            )
                                    else if (_failed)
                                        GolfState.failed(context, _load)
                                    else if (courses.isEmpty)
                                        GolfState(
                                            title: _country == null
                                                ? t.golf_emptyTitle
                                                : t.golf_emptyCountryTitle(_country!),
                                            body: _country == null ? t.golf_emptyBody : t.golf_emptyCountryBody,
                                            action: _country == null ? null : (t.golf_seeAll, () => _pick(null)),
                                        )
                                    else
                                        for (final course in courses) _CourseCard(course: course),
                                ],
                            ),
                        ),
                    ),
                ],
            ),
        );
    }
}

class _CourseCard extends StatelessWidget {
    const _CourseCard({required this.course});

    final Course course;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Material(
                color: c.surface,
                clipBehavior: Clip.antiAlias,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: c.border),
                ),
                child: InkWell(
                    onTap: () => context.push('/golf/${course.slug}'),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            PhotoPlaceholder(
                                image: course.images.firstOrNull,
                                label: course.name,
                                height: 150,
                                radius: 0,
                                golf: true,
                            ),
                            Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        Text(
                                            course.name,
                                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                            [
                                                course.place,
                                                t.golf_holes(course.holes),
                                                if (course.par != null) t.golf_par(course.par!),
                                            ].join(' · '),
                                            style: TextStyle(fontSize: 13, color: c.textMuted),
                                        ),
                                        if (course.greenFeeFrom != null) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                                t.golf_greenFeesFrom(formatMoney(course.greenFeeFrom!, course.currency)),
                                                style: TextStyle(fontWeight: FontWeight.w600, color: c.textPrimary),
                                            ),
                                        ],
                                    ],
                                ),
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}
