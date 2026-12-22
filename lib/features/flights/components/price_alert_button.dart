import 'package:flutter/material.dart';

import 'package:cheapest_go_mobile/l10n/generated/app_localizations.dart';
import 'package:cheapest_go_mobile/shared/alerts/price_alerts.dart';
import 'package:cheapest_go_mobile/shared/errors/api_error.dart';
import 'package:cheapest_go_mobile/shared/theme/tokens/generated/tw_palette.dart';

/// "Track Price" beside the results heading — V2's `PriceAlertButton`.
///
/// Asks api-v2 whether this route is already watched for these travellers and this cabin, and
/// lets the traveller start or stop watching it. api-v2 emails them when the fare drops.
class PriceAlertButton extends StatefulWidget {
    const PriceAlertButton({
        required this.origin,
        required this.destination,
        required this.adults,
        required this.cabin,
        this.dark = false,
        super.key,
    });

    /// Three-letter airport codes, as api-v2 requires them.
    final String origin;
    final String destination;
    final int adults;
    final String cabin;
    final bool dark;

    @override
    State<PriceAlertButton> createState() => _PriceAlertButtonState();
}

enum _AlertState { loading, idle, active }

class _PriceAlertButtonState extends State<PriceAlertButton> {
    _AlertState _state = _AlertState.loading;
    String? _alertId;

    @override
    void initState() {
        super.initState();
        _check();
    }

    @override
    void didUpdateWidget(PriceAlertButton old) {
        super.didUpdateWidget(old);
        if (old.origin != widget.origin ||
            old.destination != widget.destination ||
            old.adults != widget.adults ||
            old.cabin != widget.cabin) {
            _check();
        }
    }

    Future<void> _check() async {
        setState(() => _state = _AlertState.loading);
        try {
            final alerts = await priceAlertsApi.list();
            if (!mounted) return;
            final existing = alerts.where((a) => a.watches(
                origin: widget.origin,
                destination: widget.destination,
                adults: widget.adults,
                cabin: widget.cabin,
            )).firstOrNull;
            setState(() {
                _alertId = existing?.id;
                _state = existing == null ? _AlertState.idle : _AlertState.active;
            });
        } catch (_) {
            // Unreadable is not "watched": the button offers to start, and starting says why
            // if it cannot.
            if (mounted) setState(() => _state = _AlertState.idle);
        }
    }

    Future<void> _toggle() async {
        final messenger = ScaffoldMessenger.maybeOf(context);
        final wasActive = _state == _AlertState.active;
        final id = _alertId;
        setState(() => _state = _AlertState.loading);
        try {
            if (wasActive && id != null) {
                await priceAlertsApi.delete(id);
                if (!mounted) return;
                setState(() {
                    _alertId = null;
                    _state = _AlertState.idle;
                });
            } else {
                final alert = await priceAlertsApi.create(
                    origin: widget.origin,
                    destination: widget.destination,
                    cabin: widget.cabin,
                    adults: widget.adults,
                );
                if (!mounted) return;
                setState(() {
                    _alertId = alert.id;
                    _state = _AlertState.active;
                });
            }
        } catch (error) {
            if (!mounted) return;
            setState(() => _state = wasActive ? _AlertState.active : _AlertState.idle);
            // api-v2's own sentence — the 10-alert limit, a route it cannot watch — or V2's
            // sign-in line for the refusal that asks something of the traveller.
            final t = AppLocalizations.of(context)!;
            final message = error is ApiError && error.status == 401
                ? t.flights_priceAlert_signInRequired
                : error is ApiError
                    ? error.message
                    : t.flights_priceAlert_signInRequired;
            messenger?.showSnackBar(SnackBar(content: Text(message)));
        }
    }

    @override
    Widget build(BuildContext context) {
        final t = AppLocalizations.of(context)!;
        final dark = widget.dark;
        final active = _state == _AlertState.active;
        final loading = _state == _AlertState.loading;

        final foreground = active
            ? (dark ? TwPalette.emerald400 : TwPalette.emerald700)
            : (dark ? Colors.white70 : TwPalette.slate600);
        final background = active
            ? (dark ? const Color(0x4D064E3B) : TwPalette.emerald50)
            : (dark ? TwPalette.slate900 : Colors.white);
        final border = active
            ? (dark ? TwPalette.emerald700 : TwPalette.emerald200)
            : (dark ? const Color(0x1AFFFFFF) : TwPalette.slate200);

        return Tooltip(
            message: active ? t.flights_priceAlert_remove : t.flights_priceAlert_emailMe,
            child: Material(
                color: background,
                shape: StadiumBorder(side: BorderSide(color: border)),
                child: InkWell(
                    customBorder: const StadiumBorder(),
                    onTap: loading ? null : _toggle,
                    child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                                if (loading)
                                    SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
                                    )
                                else
                                    Icon(
                                        active ? Icons.notifications_off_outlined : Icons.price_change_outlined,
                                        size: 16,
                                        color: foreground,
                                    ),
                                const SizedBox(width: 6),
                                Text(
                                    loading
                                        ? t.flights_priceAlert_loading
                                        : active
                                            ? t.flights_priceAlert_active
                                            : t.flights_priceAlert_track,
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: foreground),
                                ),
                            ],
                        ),
                    ),
                ),
            ),
        );
    }
}
