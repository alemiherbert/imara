import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/money.dart';
import '../data/store.dart';
import '../domain/ledger.dart';
import '../ui/inputs.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

/// What each member would take home if the cycle ended today.
class ShareOutScreen extends ConsumerWidget {
  const ShareOutScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final out = ShareOut(g);
    final cur = g.rules.currency;
    final c = context.c;
    final rows = [...out.rows]..sort((a, b) => b.net.compareTo(a.net));
    return AppPage(
      title: 'Share-out',
      slivers: [
        box(
          SummaryCard(
            hero: true,
            label: 'One share is worth',
            value: cur.format(out.perShare.floor()),
            trailing: Pill('+${(out.growth * 100).toStringAsFixed(1)}%', tone: Tone.warn),
            children: [
              Figures(onHero: true, items: [('Bought at', money(g.rules.shareValue)), ('To share', money(out.fund))]),
            ],
          ),
        ),
        box(
          Section(
            title: 'If the cycle ended today',
            footer: out.remainder > 0 ? '${cur.format(out.remainder)} left after rounding goes to the social fund.' : null,
            children: [
              for (final r in rows)
                Tile(
                  leading: Badge40(text: r.member.initials, background: r.paysIn ? c.dangerSoft : null, foreground: r.paysIn ? c.onDangerSoft : null),
                  title: r.member.name,
                  subtitle: r.debt > 0 ? '${r.shares} shares · less loan ${money(r.debt)}' : '${r.shares} shares · saved ${money(r.saved)}',
                  subtitleColor: r.paysIn ? c.danger : null,
                  trailing: r.paysIn ? Amount(-r.net, sign: 'pays ') : Amount(r.net),
                  trailingSub: r.paysIn ? null : '+${money(r.profit)}',
                ),
            ],
          ),
        ),
      ],
    );
  }
}
