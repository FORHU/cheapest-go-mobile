import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:cheapest_go_mobile/features/profile/components/confirm_email_box.dart';
import 'package:cheapest_go_mobile/features/profile/components/delete_account_section.dart';
import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/account/account_details.dart';
import 'package:cheapest_go_mobile/shared/account/account_preferences.dart';
import 'package:cheapest_go_mobile/shared/alerts/price_alerts.dart';
import 'package:cheapest_go_mobile/shared/saved/saved_trip.dart';
import 'package:cheapest_go_mobile/shared/saved/saved_trips_store.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/app_colors.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';
import 'package:cheapest_go_mobile/shared/utils/format.dart';
import 'package:cheapest_go_mobile/shared/utils/money.dart';

/// **My Account** — V2's `/account` (`account-view.tsx`): a title, a line under it, and four
/// tabs — Profile, Preferences, Saved, Alerts.
///
/// Two departures, both from decisions already made here:
///  * Preferences has no language or currency. A brand fixes both (ADR-0007), so there is
///    nothing to pick; the email-notifications switch is the one preference left to save.
///  * The tab labels are V2's section titles ("Saved Trips", "Price Alerts"). V2's own tabs
///    are English literals with no translation, and these are the same words, translated.
///
/// Theme, map tier, help and the legal documents stay in the settings sheet, which is where a
/// web visitor finds their equivalents.
class AccountView extends StatelessWidget {
    const AccountView({
        required this.email,
        required this.displayName,
        required this.onChangePassword,
        required this.onDeleted,
        this.isAdmin = false,
        this.initialTab = 0,
        super.key,
    });

    final String email;
    final String displayName;
    final bool isAdmin;

    /// Sends the reset link to [email]. Supplied by the app layer, which owns the auth API.
    final Future<void> Function() onChangePassword;

    /// The account has been deleted: signs this device out and leaves. Supplied by the app layer.
    final VoidCallback onDeleted;

    /// 0 Profile, 1 Preferences, 2 Saved, 3 Alerts.
    final int initialTab;

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;

        return DefaultTabController(
            length: 4,
            initialIndex: initialTab.clamp(0, 3),
            child: Scaffold(
                backgroundColor: c.background,
                appBar: AppBar(
                    backgroundColor: c.background,
                    surfaceTintColor: Colors.transparent,
                    leading: IconButton(
                        icon: const Icon(Icons.arrow_back_rounded),
                        tooltip: t.common_goBack,
                        onPressed: () => context.canPop() ? context.pop() : context.go('/'),
                    ),
                ),
                body: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                        Padding(
                            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                    Text(t.account_title,
                                        style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                    const SizedBox(height: 4),
                                    Text(t.account_subtitle, style: TextStyle(fontSize: 14, color: c.textMuted)),
                                ],
                            ),
                        ),
                        TabBar(
                            isScrollable: true,
                            tabAlignment: TabAlignment.start,
                            labelColor: TwPalette.blue600,
                            unselectedLabelColor: c.textMuted,
                            indicatorColor: TwPalette.blue600,
                            tabs: [
                                Tab(icon: const Icon(Icons.person_outline_rounded, size: 16), text: t.account_profile_title, iconMargin: EdgeInsets.zero),
                                Tab(icon: const Icon(Icons.settings_outlined, size: 16), text: t.account_preferences_title, iconMargin: EdgeInsets.zero),
                                Tab(icon: const Icon(Icons.favorite_border_rounded, size: 16), text: t.account_savedTrips_title, iconMargin: EdgeInsets.zero),
                                Tab(icon: const Icon(Icons.notifications_none_rounded, size: 16), text: t.account_priceAlerts_title, iconMargin: EdgeInsets.zero),
                            ],
                        ),
                        Expanded(
                            child: TabBarView(
                                children: [
                                    _ProfileTab(
                                        email: email,
                                        displayName: displayName,
                                        isAdmin: isAdmin,
                                        onChangePassword: onChangePassword,
                                        onDeleted: onDeleted,
                                    ),
                                    const _PreferencesTab(),
                                    const _SavedTab(),
                                    const _AlertsTab(),
                                ],
                            ),
                        ),
                    ],
                ),
            ),
        );
    }
}

// ─── Profile ──────────────────────────────────────────────────────────────────

class _ProfileTab extends StatefulWidget {
    const _ProfileTab({required this.email, required this.displayName, required this.isAdmin, required this.onChangePassword, required this.onDeleted});

    final String email;
    final String displayName;
    final bool isAdmin;
    final Future<void> Function() onChangePassword;
    final VoidCallback onDeleted;

    @override
    State<_ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<_ProfileTab> {
    bool _sending = false;
    bool _sent = false;
    String? _error;

    bool? _hasPassword;
    bool _confirmEmail = false;
    bool _deleted = false;

    @override
    void initState() {
        super.initState();
        _loadDetails();
    }

    /// Whether there is a password to ask for, and an address still to confirm. Unknown is taken
    /// as "has a password": asking for one the API does not need costs a field, while not asking
    /// for one it does need costs a refused request.
    Future<void> _loadDetails() async {
        try {
            final d = await accountDetailsApi.get();
            if (!mounted) return;
            setState(() {
                _hasPassword = d.hasPassword != false;
                _confirmEmail = d.emailVerified == false;
            });
        } catch (_) {
            if (mounted) setState(() => _hasPassword = true);
        }
    }

    String get _initials {
        final source = widget.displayName.trim().isNotEmpty ? widget.displayName.trim() : widget.email;
        final parts = source.split(RegExp(r'[\s@.]+')).where((p) => p.isNotEmpty).toList();
        if (parts.isEmpty) return '?';
        final letters = parts.length == 1 ? parts.first.substring(0, 1) : '${parts[0][0]}${parts[1][0]}';
        return letters.toUpperCase();
    }

    Future<void> _changePassword() async {
        setState(() {
            _sending = true;
            _error = null;
        });
        try {
            await widget.onChangePassword();
            if (mounted) setState(() => _sent = true);
        } catch (error) {
            if (mounted) setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
        } finally {
            if (mounted) setState(() => _sending = false);
        }
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;

        if (_deleted) {
            return ListView(
                padding: const EdgeInsets.all(20),
                children: [
                    Semantics(
                        liveRegion: true,
                        child: Text(t.account_deleteAccount_doneTitle,
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
                    ),
                    const SizedBox(height: 8),
                    Text(t.account_deleteAccount_doneBody, style: TextStyle(fontSize: 14, color: c.textMuted)),
                    const SizedBox(height: 16),
                    // Signing out here would close this page, and this message with it.
                    FilledButton(onPressed: widget.onDeleted, child: Text(t.account_deleteAccount_home)),
                ],
            );
        }

        return ListView(
            padding: const EdgeInsets.all(20),
            children: [
                Text(t.account_profile_subtitle, style: TextStyle(fontSize: 14, color: c.textMuted)),
                const SizedBox(height: 20),
                Row(
                    children: [
                        CircleAvatar(
                            radius: 28,
                            backgroundColor: TwPalette.blue600,
                            child: Text(_initials,
                                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Colors.white)),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                            child: Text(widget.displayName.isEmpty ? widget.email : widget.displayName,
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: c.textPrimary)),
                        ),
                        if (widget.isAdmin)
                            Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(color: TwPalette.amber100, borderRadius: BorderRadius.circular(999)),
                                child: Text(t.account_profile_admin,
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: TwPalette.amber700)),
                            ),
                    ],
                ),
                const SizedBox(height: 24),
                _Field(label: t.auth_signIn_emailLabel, value: widget.email),
                const SizedBox(height: 14),
                _Field(label: t.account_profile_displayName, value: widget.displayName.isEmpty ? '—' : widget.displayName),
                if (_confirmEmail) ...[
                    const SizedBox(height: 24),
                    ConfirmEmailBox(email: widget.email),
                ],
                const SizedBox(height: 24),
                Text(t.account_profile_password,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textMuted)),
                const SizedBox(height: 8),
                if (_sent)
                    Text(t.mobile_account_resetSent(widget.email),
                        style: const TextStyle(fontSize: 14, color: TwPalette.emerald600))
                else ...[
                    Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton(
                            onPressed: _sending ? null : _changePassword,
                            child: _sending
                                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                : Text(t.mobile_account_changePassword),
                        ),
                    ),
                    if (_error != null)
                        Padding(
                            padding: const EdgeInsets.only(top: 8),
                            child: Text(_error!, style: const TextStyle(fontSize: 13, color: TwPalette.red600)),
                        ),
                ],
                const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Divider(height: 1)),
                DeleteAccountSection(
                    hasPassword: _hasPassword,
                    onDeleted: () => setState(() => _deleted = true),
                ),
            ],
        );
    }
}

class _Field extends StatelessWidget {
    const _Field({required this.label, required this.value});

    final String label;
    final String value;

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
                Text(label, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textMuted)),
                const SizedBox(height: 6),
                Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                        color: c.surfaceMuted,
                        border: Border.all(color: c.border),
                        borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(value, style: TextStyle(fontSize: 14, color: c.textPrimary)),
                ),
            ],
        );
    }
}

// ─── Preferences ──────────────────────────────────────────────────────────────

class _PreferencesTab extends StatefulWidget {
    const _PreferencesTab();

    @override
    State<_PreferencesTab> createState() => _PreferencesTabState();
}

class _PreferencesTabState extends State<_PreferencesTab> {
    bool _loading = true;
    bool _emailNotifications = true;
    bool _saving = false;
    bool _saved = false;
    String? _error;

    @override
    void initState() {
        super.initState();
        _load();
    }

    Future<void> _load() async {
        try {
            final prefs = await accountPreferences.get();
            if (!mounted) return;
            // V2's key. Held in one JSON blob server-side and shared with the web.
            setState(() => _emailNotifications = prefs['email_notifications'] != false);
        } catch (_) {
            // Defaults on failure, as V2 does.
        } finally {
            if (mounted) setState(() => _loading = false);
        }
    }

    Future<void> _save() async {
        setState(() {
            _saving = true;
            _saved = false;
            _error = null;
        });
        try {
            await accountPreferences.update({'email_notifications': _emailNotifications});
            if (mounted) setState(() => _saved = true);
        } catch (error) {
            if (mounted) setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
        } finally {
            if (mounted) setState(() => _saving = false);
        }
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        if (_loading) return const Center(child: CircularProgressIndicator());

        return ListView(
            padding: const EdgeInsets.all(20),
            children: [
                Text(t.account_preferences_subtitle, style: TextStyle(fontSize: 14, color: c.textMuted)),
                const SizedBox(height: 20),
                Text(t.account_preferences_notifications,
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: c.textMuted)),
                SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _emailNotifications,
                    onChanged: (v) => setState(() {
                        _emailNotifications = v;
                        _saved = false;
                    }),
                    title: Text(t.account_preferences_emailNotifications),
                    subtitle: Text(t.account_preferences_emailNotificationsHint),
                ),
                if (_error != null)
                    Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(_error!, style: const TextStyle(fontSize: 13, color: TwPalette.red600)),
                    ),
                const SizedBox(height: 16),
                FilledButton(
                    onPressed: _saving ? null : _save,
                    style: FilledButton.styleFrom(backgroundColor: TwPalette.blue600, padding: const EdgeInsets.symmetric(vertical: 14)),
                    child: Text(_saved ? t.mobile_account_preferencesSaved : t.mobile_account_savePreferences),
                ),
            ],
        );
    }
}

// ─── Saved ────────────────────────────────────────────────────────────────────

class _SavedTab extends StatefulWidget {
    const _SavedTab();

    @override
    State<_SavedTab> createState() => _SavedTabState();
}

class _SavedTabState extends State<_SavedTab> {
    @override
    void initState() {
        super.initState();
        savedTripsStore.refresh();
    }

    void _open(BuildContext context, SavedTrip trip) {
        final target = switch (trip.kind) {
            SavedKind.hotel => trip.route,
            // The search that found it, as V2 links it.
            SavedKind.flight => trip.deepLink.startsWith('/flights/search') ? trip.deepLink : '/flights',
        };
        if (target != null) context.push(target);
    }

    Future<void> _remove(BuildContext context, SavedTrip trip) async {
        final t = AppLocalizations.of(context)!;
        final messenger = ScaffoldMessenger.maybeOf(context);
        final ok = await savedTripsStore.remove(trip);
        if (!ok) messenger?.showSnackBar(SnackBar(content: Text(t.trips_wishlist_removeError)));
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;

        return ListenableBuilder(
            listenable: savedTripsStore,
            builder: (context, _) {
                if (!savedTripsStore.loaded) return const Center(child: CircularProgressIndicator());
                final trips = savedTripsStore.trips;
                if (trips.isEmpty) {
                    return _Empty(
                        icon: Icons.favorite_border_rounded,
                        title: t.trips_wishlist_emptyTitle,
                        body: t.account_savedTrips_hint,
                    );
                }
                return ListView.separated(
                    padding: const EdgeInsets.all(20),
                    itemCount: trips.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) {
                        final trip = trips[i];
                        final flight = trip.kind == SavedKind.flight;
                        return _Row(
                            icon: flight ? Icons.flight_rounded : Icons.hotel_rounded,
                            tint: flight ? TwPalette.blue600 : TwPalette.amber600,
                            title: trip.title,
                            subtitle: trip.subtitle,
                            note: trip.createdAt == null ? null : t.trips_wishlist_savedOn(_date(trip.createdAt!)),
                            trailing: trip.price == null ? null : formatMoney(trip.price!, trip.currency),
                            trailingNote: flight ? t.trips_wishlist_perPerson : null,
                            onTap: () => _open(context, trip),
                            deleteTooltip: t.account_savedTrips_remove,
                            onDelete: savedTripsStore.isBusy(trip.id) ? null : () => _remove(context, trip),
                            c: c,
                        );
                    },
                );
            },
        );
    }
}

// ─── Alerts ───────────────────────────────────────────────────────────────────

class _AlertsTab extends StatefulWidget {
    const _AlertsTab();

    @override
    State<_AlertsTab> createState() => _AlertsTabState();
}

class _AlertsTabState extends State<_AlertsTab> {
    List<PriceAlert>? _alerts;
    String? _removing;

    @override
    void initState() {
        super.initState();
        _load();
    }

    Future<void> _load() async {
        try {
            final alerts = await priceAlertsApi.list();
            if (mounted) setState(() => _alerts = alerts);
        } catch (_) {
            if (mounted) setState(() => _alerts = const []);
        }
    }

    Future<void> _delete(PriceAlert alert) async {
        setState(() => _removing = alert.id);
        try {
            await priceAlertsApi.delete(alert.id);
            if (mounted) setState(() => _alerts = [...?_alerts]..removeWhere((a) => a.id == alert.id));
        } catch (_) {
            // Left in the list: it was not removed, and the row says so by staying.
        } finally {
            if (mounted) setState(() => _removing = null);
        }
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final c = context.colors;
        final alerts = _alerts;
        if (alerts == null) return const Center(child: CircularProgressIndicator());

        return ListView(
            padding: const EdgeInsets.all(20),
            children: [
                Text(t.account_priceAlerts_subtitle, style: TextStyle(fontSize: 14, color: c.textMuted)),
                const SizedBox(height: 16),
                if (alerts.isEmpty)
                    _Empty(
                        icon: Icons.notifications_off_outlined,
                        title: t.account_priceAlerts_emptyTitle,
                        body: t.account_priceAlerts_emptyBody,
                    )
                else
                    for (final alert in alerts) ...[
                        _Row(
                            icon: Icons.flight_rounded,
                            tint: TwPalette.blue600,
                            title: '${alert.origin} → ${alert.destination}',
                            subtitle: alert.createdAt == null ? null : t.mobile_account_alertCreated(_date(alert.createdAt!)),
                            trailing: alert.targetPrice == null ? null : formatMoney(alert.targetPrice!, alert.currency),
                            trailingCaption: alert.targetPrice == null ? null : t.account_priceAlerts_alertAt,
                            deleteTooltip: t.account_priceAlerts_delete,
                            onDelete: _removing == alert.id ? null : () => _delete(alert),
                            c: c,
                        ),
                        const SizedBox(height: 10),
                    ],
            ],
        );
    }
}

// ─── Shared rows ──────────────────────────────────────────────────────────────

String _date(DateTime d) => '${formatShortDate(d.toLocal())}, ${d.toLocal().year}';

class _Empty extends StatelessWidget {
    const _Empty({required this.icon, required this.title, required this.body});

    final IconData icon;
    final String title;
    final String body;

    @override
    Widget build(BuildContext context) {
        final c = context.colors;
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                    CircleAvatar(radius: 28, backgroundColor: c.surfaceMuted, child: Icon(icon, color: c.textMuted)),
                    const SizedBox(height: 14),
                    Text(title, textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: c.textPrimary)),
                    const SizedBox(height: 4),
                    Text(body, textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: c.textMuted)),
                ],
            ),
        );
    }
}

class _Row extends StatelessWidget {
    const _Row({
        required this.icon,
        required this.tint,
        required this.title,
        required this.deleteTooltip,
        required this.onDelete,
        required this.c,
        this.subtitle,
        this.note,
        this.trailing,
        this.trailingNote,
        this.trailingCaption,
        this.onTap,
    });

    final IconData icon;
    final Color tint;
    final String title;
    final String? subtitle;
    final String? note;
    final String? trailing;
    final String? trailingNote;
    final String? trailingCaption;
    final VoidCallback? onTap;
    final String deleteTooltip;
    final VoidCallback? onDelete;
    final AppColors c;

    @override
    Widget build(BuildContext context) {
        return Material(
            color: c.surface,
            shape: RoundedRectangleBorder(side: BorderSide(color: c.border), borderRadius: BorderRadius.circular(12)),
            child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTap,
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 4, 12),
                    child: Row(
                        children: [
                            Container(
                                width: 36,
                                height: 36,
                                decoration: BoxDecoration(color: tint.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(8)),
                                child: Icon(icon, size: 16, color: tint),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                                child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                        Text(title, maxLines: 1, overflow: TextOverflow.ellipsis,
                                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: c.textPrimary)),
                                        if (subtitle != null)
                                            Text(subtitle!, maxLines: 1, overflow: TextOverflow.ellipsis,
                                                style: TextStyle(fontSize: 12, color: c.textMuted)),
                                        if (note != null)
                                            Text(note!, style: TextStyle(fontSize: 10, color: c.textSubtle)),
                                    ],
                                ),
                            ),
                            if (trailing != null)
                                Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                        if (trailingCaption != null)
                                            Text(trailingCaption!, style: TextStyle(fontSize: 11, color: c.textMuted)),
                                        Text(trailing!,
                                            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: c.textPrimary)),
                                        if (trailingNote != null)
                                            Text(trailingNote!, style: TextStyle(fontSize: 10, color: c.textMuted)),
                                    ],
                                ),
                            IconButton(
                                tooltip: deleteTooltip,
                                onPressed: onDelete,
                                icon: Icon(Icons.delete_outline_rounded, size: 18, color: c.textMuted),
                            ),
                        ],
                    ),
                ),
            ),
        );
    }
}
