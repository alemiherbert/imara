import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../domain/ledger.dart';
import '../ui/inputs.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'members.dart';

class LoansScreen extends ConsumerWidget {
  const LoansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final today = ref.watch(todayProvider);
    final cur = g.rules.currency;
    final late = g.loans.where((l) => l.overdueOn(today)).toList();
    final open = g.loans.where((l) => !l.repaid && !l.overdueOn(today)).toList()..sort((a, b) => a.due.compareTo(b.due));
    final repaid = g.loans.where((l) => l.repaid).toList().reversed.toList();
    Widget row(l) => LoanTile(group: g, loan: l, today: today, onTap: () => context.push('/loans/${l.id}'));
    return AppPage(
      title: 'Loans',
      large: true,
      lead: Lead.none,
      slivers: [
        box(SummaryCard(
          label: 'Out on loan',
          value: cur.format(g.onLoan),
          children: [Figures(items: [('Open loans', '${late.length + open.length}'), ('Lent this cycle', money(g.loans.fold(0, (s, l) => s + l.amount)))])],
        )),
        if (late.isNotEmpty) box(Section(title: 'Overdue', children: [for (final l in late) row(l)])),
        if (open.isNotEmpty) box(Section(title: 'Being repaid', children: [for (final l in open) row(l)])),
        if (repaid.isNotEmpty) box(Section(title: 'Repaid', children: [for (final l in repaid) row(l)])),
        if (g.loans.isEmpty) box(const _Empty()),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(32, 48, 32, 0),
        child: Text('Loans given at a meeting show here.', textAlign: TextAlign.center, style: context.t.support),
      );
}

class LoanScreen extends ConsumerWidget {
  const LoanScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final today = ref.watch(todayProvider);
    final l = g.loan(id);
    final m = g.member(l.memberId);
    final cur = g.rules.currency;
    final late = l.overdueOn(today);
    return AppPage(
      title: m.name,
      slivers: [
        box(SummaryCard(
          label: l.repaid ? 'Repaid in full' : 'Left to pay',
          value: cur.format(l.repaid ? l.total : l.balance),
          trailing: late ? const Pill('Overdue', tone: Tone.bad) : null,
          children: [
            Bar(value: l.total == 0 ? 0 : l.paid / l.total),
            const Gap(16),
            Figures(items: [('Borrowed', money(l.amount)), ('Service charge', money(l.charge))]),
          ],
        )),
        box(Section(title: 'Terms', children: [
          Tile(dense: true, title: 'Given', subtitle: 'Meeting ${l.meeting}', trailing: Text(day(l.issued))),
          Tile(dense: true, title: 'Due', trailing: Text(day(l.due))),
          Tile(dense: true, title: 'Term', trailing: Text(l.term.label)),
          Tile(dense: true, title: 'Charge', trailing: Text('${pct(l.chargeBp)} a month')),
        ])),
        box(Section(
          title: 'Payments',
          trailing: Text(money(l.paid)),
          children: l.payments.isEmpty
              ? [const Tile(dense: true, title: 'None yet')]
              : [
                  for (final p in l.payments.reversed)
                    Tile(dense: true, title: 'Meeting ${p.meeting}', subtitle: day(p.date), trailing: Amount(p.amount), onTap: () => context.go('/meetings/${p.meeting}')),
                ],
        )),
      ],
    );
  }
}
