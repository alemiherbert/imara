import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../domain/access.dart';
import '../domain/approval.dart';
import '../domain/draft.dart';
import '../domain/ledger.dart';
import '../domain/model.dart';
import 'access.dart';
import '../ui/inputs.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'meeting.dart';
import 'approvals.dart';
import 'members.dart';

class LoansScreen extends ConsumerWidget {
  const LoansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final today = ref.watch(todayProvider);
    final cur = g.rules.currency;
    final all = ref.watch(canProvider(Perm.everyoneLoans));
    final me = ref.watch(meProvider);
    final loans = all ? g.loans : g.loans.where((l) => l.memberId == me?.id).toList();
    final late = loans.where((l) => l.overdueOn(today)).toList();
    final open = loans.where((l) => !l.repaid && !l.overdueOn(today)).toList()..sort((a, b) => a.due.compareTo(b.due));
    final repaid = loans.where((l) => l.repaid).toList().reversed.toList();
    final asks = [
      for (final r in g.requests.reversed)
        if (r.change is LoanAsk && (r.open || (r.outcome == Outcome.agreed && r.loanId == null)) && (all || (r.change as LoanAsk).memberId == me?.id)) r,
    ];
    Widget row(l) => LoanTile(group: g, loan: l, today: today, onTap: () => context.push('/loans/${l.id}'));
    return AppPage(
      title: 'Loans',
      large: true,
      lead: Lead.none,
      slivers: [
        if (all)
          box(
            SummaryCard(
              label: 'Out on loan',
              value: cur.format(g.onLoan),
              children: [
                Figures(items: [('Open loans', '${late.length + open.length}'), ('Lent this cycle', money(g.loans.fold(0, (s, l) => s + l.amount)))]),
              ],
            ),
          )
        else
          box(
            SummaryCard(
              label: 'You owe',
              value: cur.format(loans.fold(0, (s, l) => s + l.balance)),
              children: [
                Figures(items: [('You can borrow up to', me == null ? '–' : money(g.loanCap(me.id))), ('Borrowed this cycle', money(loans.fold(0, (s, l) => s + l.amount)))]),
              ],
            ),
          ),
        if (me != null && g.loanCap(me.id) > 0 && !asks.any((r) => (r.change as LoanAsk).memberId == me.id))
          box(
            Section(
              children: [
                Tile(
                  leading: const Badge40(icon: Ic.add),
                  title: 'Ask for a loan',
                  subtitle: 'Up to ${money(g.loanCap(me.id))}, given at the next meeting',
                  onTap: () => askForLoan(context, ref, me),
                ),
              ],
            ),
          ),
        if (asks.isNotEmpty)
          box(
            Section(
              title: 'Asked for',
              children: [
                for (final r in asks)
                  Tile(
                    leading: Badge40(icon: r.open ? Ic.clock : Ic.check, background: r.open ? context.c.brass : context.c.mint, foreground: r.open ? context.c.onBrass : context.c.onMint),
                    title: g.member((r.change as LoanAsk).memberId).name,
                    subtitle: r.open ? 'Waiting · ${standing(g, r)}' : 'Agreed · to be given ${day(g.nextMeetingDate)}',
                    trailing: Amount((r.change as LoanAsk).amount),
                    onTap: () => openRequest(context, r.id),
                  ),
              ],
            ),
          ),
        if (late.isNotEmpty) box(Section(title: 'Overdue', children: [for (final l in late) row(l)])),
        if (open.isNotEmpty) box(Section(title: 'Being repaid', children: [for (final l in open) row(l)])),
        if (repaid.isNotEmpty) box(Section(title: 'Repaid', children: [for (final l in repaid) row(l)])),
        if (loans.isEmpty) box(_Empty(all: all)),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty({required this.all});
  final bool all;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(32, 48, 32, 0),
    child: Text(all ? 'Loans given at a meeting show here.' : 'You have no loans this cycle.', textAlign: TextAlign.center, style: context.t.support),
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
    if (l.memberId != ref.watch(meProvider)?.id && !ref.watch(canProvider(Perm.everyoneLoans))) return const NotAllowed(title: 'Loan', what: 'other members\u2019 loans');
    final cur = g.rules.currency;
    final late = l.overdueOn(today);
    return AppPage(
      title: m.name,
      slivers: [
        box(
          SummaryCard(
            label: l.repaid ? 'Repaid in full' : 'Left to pay',
            value: cur.format(l.repaid ? l.total : l.balance),
            trailing: late ? const Pill('Overdue', tone: Tone.bad) : null,
            children: [
              Bar(value: l.total == 0 ? 0 : l.paid / l.total),
              const Gap(16),
              Figures(items: [('Borrowed', money(l.amount)), ('Service charge', money(l.charge))]),
            ],
          ),
        ),
        box(
          Section(
            title: 'Terms',
            children: [
              Tile(dense: true, title: 'Given', subtitle: 'Meeting ${l.meeting}', trailing: Text(day(l.issued))),
              Tile(dense: true, title: 'Due', trailing: Text(day(l.due))),
              Tile(dense: true, title: 'Term', trailing: Text(l.term.label)),
              Tile(dense: true, title: 'Charge', trailing: Text('${pct(l.chargeBp)} a month')),
            ],
          ),
        ),
        box(
          Section(
            title: 'Payments',
            trailing: Text(money(l.paid)),
            children: l.payments.isEmpty
                ? [const Tile(dense: true, title: 'None yet')]
                : [
                    for (final p in l.payments.reversed)
                      Tile(dense: true, title: 'Meeting ${p.meeting}', subtitle: day(p.date), trailing: Amount(p.amount), onTap: () => context.go('/meetings/${p.meeting}')),
                  ],
          ),
        ),
      ],
    );
  }
}

/// A member asks for a loan between meetings. Where the group requires it, others agree first.
Future<void> askForLoan(BuildContext context, WidgetRef ref, Member me) async {
  final g = ref.read(groupProvider)!;
  final n = await showSheet<NewLoan>(
    context,
    title: 'Ask for a loan',
    builder: (_) => LoanSheet(group: g, member: me, cap: g.loanCap(me.id), date: g.nextMeetingDate, asking: true),
  );
  if (n == null || !context.mounted) return;
  final done = ref.read(groupProvider.notifier).askLoan(n.memberId, n.amount, n.term);
  tell(context, done ? 'Asked. The loan is given at the next meeting.' : 'Asked. It is given at the next meeting once enough people agree.');
}
