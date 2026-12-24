import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../domain/access.dart';
import 'access.dart';
import '../domain/ledger.dart';
import '../domain/model.dart';
import '../ui/inputs.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';

class MeetingsScreen extends ConsumerWidget {
  const MeetingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    if (!ref.watch(canProvider(Perm.meetingRecords))) return const NotAllowed(title: 'Meetings', what: 'meeting records');
    return AppPage(
      title: 'Meetings',
      slivers: [
        box(
          Section(
            children: [
              for (final m in g.meetings.reversed)
                Tile(
                  leading: Badge40(text: '${m.number}', background: m.loanMeeting ? context.c.brass : null, foreground: m.loanMeeting ? context.c.onBrass : null),
                  title: day(m.date),
                  subtitle: '${m.present} of ${m.attendance.length} here${m.loansGiven.isEmpty ? '' : ' · ${plural(m.loansGiven.length, 'loan')}'}',
                  trailing: Amount(g.loanFundChange(m), sign: g.loanFundChange(m) >= 0 ? '+' : null),
                  onTap: () => context.push('/meetings/${m.number}'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One meeting as the secretary wrote it: money in, money out, who came, and the box.
class MeetingRecordScreen extends ConsumerWidget {
  const MeetingRecordScreen({super.key, required this.number});
  final int number;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    if (!ref.watch(canProvider(Perm.meetingRecords))) return const NotAllowed(title: 'Meeting', what: 'meeting records');
    final m = g.meetings.firstWhere((x) => x.number == number);
    final cur = g.rules.currency;
    final shares = m.sharesBought * g.rules.shareValue;
    final repaid = m.repayments.values.fold(0, (s, v) => s + v);
    final fines = m.fines.fold(0, (s, f) => s + f.amount);
    final lent = m.loansGiven.fold(0, (s, id) => s + g.loan(id).amount);
    final social = m.social.values.fold(0, (s, v) => s + v);
    final late = [
      for (final e in m.attendance.entries)
        if (e.value == Attend.late) g.member(e.key).firstName,
    ];
    final away = [
      for (final e in m.attendance.entries)
        if (e.value == Attend.absent) g.member(e.key).firstName,
    ];
    final sent = [
      for (final e in m.attendance.entries)
        if (e.value == Attend.sent) g.member(e.key).firstName,
    ];
    return AppPage(
      title: 'Meeting $number',
      slivers: [
        box(
          SummaryCard(
            label: 'Collected on ${day(m.date)}',
            value: cur.format(shares + repaid + fines),
            trailing: m.loanMeeting ? const Pill('Loans', tone: Tone.warn) : null,
            children: [
              Figures(items: [('Here', '${m.present} of ${m.attendance.length}'), lent > 0 ? ('Lent', money(lent)) : ('Shares bought', '${m.sharesBought}')]),
            ],
          ),
        ),
        box(
          Section(
            title: 'Into the loan fund',
            children: [
              Tile(dense: true, title: 'Shares', subtitle: plural(m.sharesBought, 'share'), trailing: Amount(shares)),
              if (repaid > 0) Tile(dense: true, title: 'Repayments', subtitle: plural(m.repayments.length, 'loan'), trailing: Amount(repaid)),
              if (fines > 0) Tile(dense: true, title: 'Fines', subtitle: plural(m.fines.length, 'fine'), trailing: Amount(fines)),
              for (final id in m.loansGiven) Tile(dense: true, title: 'Loan to ${g.member(g.loan(id).memberId).firstName}', subtitle: g.loan(id).term.label, trailing: Amount(-g.loan(id).amount)),
            ],
          ),
        ),
        box(
          Section(
            title: 'Social fund',
            children: [
              Tile(dense: true, title: 'Paid in', subtitle: plural(m.social.length, 'member'), trailing: Amount(social)),
              for (final gr in m.grants) Tile(dense: true, title: '${gr.reason} · ${g.member(gr.memberId).firstName}', trailing: Amount(-gr.amount)),
            ],
          ),
        ),
        if (late.isNotEmpty || away.isNotEmpty || sent.isNotEmpty)
          box(Section(title: 'Attendance', children: [if (late.isNotEmpty) _Names('Late', late), if (sent.isNotEmpty) _Names('Sent someone', sent), if (away.isNotEmpty) _Names('Absent', away)])),
        box(
          Section(
            title: 'The box',
            children: [
              if (m.counted != null) Tile(dense: true, title: 'Counted', trailing: Amount(m.counted!)),
              Tile(dense: true, title: 'Locked by', subtitle: m.keys.map((k) => g.member(k).firstName).join(', ')),
            ],
          ),
        ),
      ],
    );
  }
}

class _Names extends StatelessWidget {
  const _Names(this.label, this.names);
  final String label;
  final List<String> names;
  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('$label · ${names.length}', style: t.body),
          const SizedBox(height: 2),
          Text(names.join(', '), style: t.support),
        ],
      ),
    );
  }
}
