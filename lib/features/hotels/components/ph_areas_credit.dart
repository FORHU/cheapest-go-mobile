import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:cheapest_go_mobile/features/hotels/components/stay_chrome.dart';

/// The credit V2 prints under Philippine stay results: api-v2 places stays in areas drawn from
/// the national boundary dataset, whose CC BY 3.0 IGO licence asks for it.
///
/// A licence credit, not copy: names and a licence, the same in every language, as V2 writes
/// it. Tapping it opens the dataset.
class PhAreasCredit extends StatelessWidget {
    const PhAreasCredit({super.key});

    static final dataset = Uri.parse('https://data.humdata.org/dataset/cod-ab-phl');

    @override
    Widget build(BuildContext context) {
        final skin = StaySkin.of(context);
        return Semantics(
            link: true,
            child: InkWell(
                onTap: () => launchUrl(dataset, mode: LaunchMode.externalApplication),
                child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                        '© NAMRIA / PSA via OCHA · CC BY 3.0 IGO',
                        style: TextStyle(fontSize: 12, color: skin.muted),
                    ),
                ),
            ),
        );
    }
}
