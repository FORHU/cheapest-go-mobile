import 'package:flutter/material.dart';

import 'package:cheapest_go_mobile/features/golf/api/golf_api.dart';
import 'package:cheapest_go_mobile/features/golf/lib/golf_rules.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/components/app_buttons.dart';
import 'package:cheapest_go_mobile/shared/components/ui_kit.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';

/// Pieces the golf screens share.

/// V2's copy counts with `#`, which gen-l10n leaves in.
String counted(String message, num count) => message.replaceAll('#', '$count');

String playersText(AppLocalizations t, int players) => counted(t.golf_teeTimes_playerCount(players), players);

String extraName(AppLocalizations t, String code) => switch (code) {
    'club_rental' => t.golf_booking_extraNames_club_rental,
    'caddie' => t.golf_booking_extraNames_caddie,
    'cart' => t.golf_booking_extraNames_cart,
    'lessons' => t.golf_booking_extraNames_lessons,
    'range_balls' => t.golf_booking_extraNames_range_balls,
    _ => code,
};

/// The screen's own bar: back, and what this is.
class GolfBar extends StatelessWidget {
    const GolfBar({required this.title, this.onBack, super.key});

    final String title;
    final VoidCallback? onBack;

    @override
    Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Row(
            children: [
                if (onBack != null) ...[
                    CircleIconButton(
                        icon: Icons.chevron_left_rounded,
                        tooltip: AppLocalizations.of(context)!.golf_back,
                        onPressed: onBack!,
                    ),
                    const SizedBox(width: 12),
                ],
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
            ],
        ),
    );
}

class GolfPanel extends StatelessWidget {
    const GolfPanel({required this.child, this.title, super.key});

    final String? title;
    final Widget child;

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        // A Material, not a coloured box: the pills on it draw their ink on whatever is under them.
        return Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Material(
                color: c.surface,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(color: c.border),
                ),
                child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                            if (title != null) ...[
                                Text(title!, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                const SizedBox(height: 10),
                            ],
                            child,
                        ],
                    ),
                ),
            ),
        );
    }
}

/// Why there is nothing here, and what to do about it.
class GolfState extends StatelessWidget {
    const GolfState({required this.title, required this.body, this.icon = Icons.golf_course_rounded, this.action, super.key});

    /// Something went wrong on our side, or on the way.
    static Widget failed(BuildContext context, VoidCallback retry) {
        final t = AppLocalizations.of(context)!;
        return GolfState(
            icon: Icons.error_outline_rounded,
            title: t.golf_errorTitle,
            body: t.golf_errorBody,
            action: (t.golf_retry, retry),
        );
    }

    final IconData icon;
    final String title;
    final String body;
    final (String, VoidCallback)? action;

    @override
    Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 32),
        child: EmptyState(
            icon: icon,
            title: title,
            message: body,
            action: action == null ? null : AppPrimaryButton(label: action!.$1, onPressed: action!.$2),
        ),
    );
}

/// The tee time and what it costs: at checkout, and on the booking's own page.
class RoundSummary extends StatelessWidget {
    const RoundSummary({required this.course, required this.startsAt, required this.players, required this.price, super.key});

    final RoundCourse course;
    final DateTime startsAt;
    final int players;
    final RoundPrice price;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final at = roundClock(startsAt, course.timezone);
        Widget row(String label, String value, {bool strong = false}) => Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Expanded(
                        child: Text(
                            label,
                            style: TextStyle(
                                fontSize: 14,
                                fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
                                color: strong ? c.textPrimary : c.textMuted,
                            ),
                        ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Text(
                            value,
                            textAlign: TextAlign.end,
                            style: TextStyle(
                                fontSize: strong ? 17 : 14,
                                fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
                                color: c.textPrimary,
                            ),
                        ),
                    ),
                ],
            ),
        );
        return GolfPanel(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                    Row(
                        children: [
                            PhotoPlaceholder(image: course.image, label: '', width: 64, height: 64, golf: true),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        Text(
                                            course.name,
                                            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.textPrimary),
                                        ),
                                        Text(
                                            '${course.city} · ${course.country}',
                                            style: TextStyle(fontSize: 13, color: c.textMuted),
                                        ),
                                    ],
                                ),
                            ),
                        ],
                    ),
                    const SizedBox(height: 10),
                    row(t.golf_booking_date, at.date),
                    row(
                        t.golf_booking_time,
                        at.onCourseClock ? at.time : t.golf_booking_yourTime(at.time),
                    ),
                    row(t.golf_booking_players, '$players'),
                    Divider(height: 20, color: c.border),
                    row(t.golf_booking_greenFee, golfMoney(price.greenFee, price.currency)),
                    for (final e in price.extras)
                        row(
                            t.golf_booking_extraLine(extraName(t, e.code), e.quantity),
                            golfMoney(e.total, price.currency),
                        ),
                    row(t.golf_booking_serviceFee, golfMoney(price.serviceFee, price.currency)),
                    row(t.golf_booking_total, golfMoney(price.total, price.currency), strong: true),
                ],
            ),
        );
    }
}

/// How a tee time is asked for when none of the listed ones fit: the support chat, already written.
typedef AskTeam = void Function(String draft);
