/// Holding a meeting: one step at a time, in the order the group does it at the box.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../domain/approval.dart';
import '../domain/draft.dart';
import '../domain/ledger.dart';
import '../domain/model.dart';
import '../ui/inputs.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'approvals.dart';

class MeetingScreen extends ConsumerWidget {
  const MeetingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider);
    final d = ref.watch(meetingProvider);
    if (g == null || d == null) return const SizedBox.shrink();
    final store = ref.read(meetingProvider.notifier);
    final steps = d.steps(g);
    final at = d.step.clamp(0, steps.length - 1);
    final stage = steps[at];
    final last = at == steps.length - 1;
    void go(int i) => store.edit((x) => x.copyWith(step: i));

    final (ready, nextLabel) = switch (stage) {
      Stage.roll => (d.marked == g.members.length, 'Next: ${steps[at + 1].label}'),
      Stage.close => (d.counted != null && (_keyHolders(g).isEmpty || d.keys.length == _keyHolders(g).length), 'Close the meeting'),
      _ => (true, 'Next: ${steps[at + 1].label}'),
    };

    Future<void> finish() async {
      final ok = await confirm(context, title: 'Close meeting ${d.number}?', body: 'The record is saved and the box is locked.', action: 'Close meeting');
      if (!ok || !context.mounted) return;
      store.close();
      final messenger = ScaffoldMessenger.maybeOf(context);
      context.pop();
      messenger?.showSnackBar(SnackBar(content: Text('Meeting ${d.number} saved')));
    }

    return PopScope(
      canPop: at == 0,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) go(at - 1);
      },
      child: AppPage(
        title: 'Meeting ${d.number}',
        lead: Lead.close,
        closeLabel: 'Close',
        onLead: () => context.pop(),
        slivers: [
          box(
            Padding(
              padding: EdgeInsets.fromLTRB(16, context.ios ? 4 : 0, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StepBar(count: steps.length, index: at),
                  const SizedBox(height: 20),
                  Text(
                    stage.label,
                    style: context.t.title.copyWith(fontSize: context.ios ? 28 : 28, height: 34 / 28, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  Text(_summary(stage, g, d), style: context.t.support, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ),
          ...switch (stage) {
            Stage.roll => _roll(context, g, d, store),
            Stage.social => _social(context, g, d, store),
            Stage.shares => _shares(context, g, d, store),
            Stage.repay => _repay(context, g, d, store),
            Stage.fines => _fines(context, g, d, store),
            Stage.loans => _loans(context, ref, g, d, store),
            Stage.close => _close(context, g, d, store),
          },
        ],
        bottom: Row(
          children: [
            if (at > 0) ...[_BackButton(onTap: () => go(at - 1)), const SizedBox(width: 12)],
            Expanded(child: MainButton(nextLabel, onTap: !ready ? null : (last ? finish : () => go(at + 1)))),
          ],
        ),
      ),
    );
  }

  String _summary(Stage s, Group g, Draft d) {
    final cur = g.rules.currency;
    switch (s) {
      case Stage.roll:
        final here = g.members.where((m) => d.here(m.id)).length;
        final left = g.members.length - d.marked;
        return left > 0 ? '$here here · $left to mark' : '$here of ${g.members.length} here';
      case Stage.social:
        final out = d.grantsOut();
        return '${cur.format(d.socialIn(g))} in${out > 0 ? ' · ${money(out)} given out' : ''}';
      case Stage.shares:
        return '${plural(d.sharesTotal(), 'share')} · ${cur.format(d.sharesIn(g))}';
      case Stage.repay:
        return '${cur.format(d.repaidIn())} repaid';
      case Stage.fines:
        return '${cur.format(d.finesIn(g))} in fines';
      case Stage.loans:
        return '${cur.format(d.expected(g))} left to lend';
      case Stage.close:
        return 'Count the money, then lock up';
    }
  }
}

List<Member> _keyHolders(Group g) => g.members.where((m) => m.roles.contains(Role.keyHolder)).toList();

class _BackButton extends StatelessWidget {
  const _BackButton({required this.onTap});
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final size = context.ios ? 50.0 : 48.0;
    return Semantics(
      button: true,
      label: 'Back',
      child: Material(
        color: c.card,
        shape: context.ios ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)) : const CircleBorder(),
        child: InkWell(
          customBorder: context.ios ? RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)) : const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Center(child: AppIcon(Ic.back, color: c.text)),
          ),
        ),
      ),
    );
  }
}

// ── Roll call ────────────────────────────────────────────────────────────

List<Widget> _roll(BuildContext context, Group g, Draft d, MeetingStore store) {
  final unmarked = g.members.where((m) => d.attendance[m.id] == null).toList();
  void set(String id, Attend a) => store.edit((x) => x.copyWith(attendance: {...x.attendance, id: a}));
  return [
    if (unmarked.isNotEmpty)
      box(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: SmallButton(
              unmarked.length == g.members.length ? 'Everyone is here' : 'The rest are here',
              onTap: () {
                tick();
                store.edit((x) => x.copyWith(attendance: {...x.attendance, for (final m in unmarked) m.id: Attend.present}));
              },
            ),
          ),
        ),
      ),
    box(
      Section(
        children: [
          for (final m in g.members)
            _AttendRow(
              member: m,
              value: d.attendance[m.id],
              onChanged: (a) => set(m.id, a),
              onMore: () async {
                final a = await _chooseAttend(context, m, d.attendance[m.id]);
                if (a != null) set(m.id, a);
              },
            ),
        ],
      ),
    ),
  ];
}

class _AttendRow extends StatelessWidget {
  const _AttendRow({required this.member, required this.value, required this.onChanged, required this.onMore});
  final Member member;
  final Attend? value;
  final ValueChanged<Attend> onChanged;
  final VoidCallback onMore;
  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return InkWell(
      onTap: onMore,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: context.ios ? 56 : 60),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(member.name, style: t.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (value == Attend.sent) Text('Sent someone', style: t.support),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _AttendPicker(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

/// Here, late or away, in one tap. "Sent someone" is in the row's own menu.
class _AttendPicker extends StatelessWidget {
  const _AttendPicker({required this.value, required this.onChanged});
  final Attend? value;
  final ValueChanged<Attend> onChanged;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    Widget opt(Attend a, Ic icon, String label, Color on, Color onFg) {
      final sel = value == a || (a == Attend.present && value == Attend.sent);
      return Semantics(
        button: true,
        selected: sel,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            tick();
            onChanged(a);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 44,
            height: 36,
            decoration: BoxDecoration(color: sel ? on : Colors.transparent, borderRadius: BorderRadius.circular(18)),
            child: AppIcon(icon, size: 20, color: sel ? onFg : c.outline),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(color: context.ios ? c.bg : c.bg.withValues(alpha: .7), borderRadius: BorderRadius.circular(20)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          opt(Attend.present, Ic.check, 'Here', c.mint, c.onMint),
          opt(Attend.late, Ic.clock, 'Late', c.brass, c.onBrass),
          opt(Attend.absent, Ic.away, 'Absent', c.dangerSoft, c.onDangerSoft),
        ],
      ),
    );
  }
}

Future<Attend?> _chooseAttend(BuildContext context, Member m, Attend? current) => showSheet<Attend>(
  context,
  title: m.name,
  builder: (ctx) => Padding(
    padding: const EdgeInsets.only(bottom: 24),
    child: Section(
      children: [
        for (final (a, label) in const [(Attend.present, 'Here'), (Attend.late, 'Late'), (Attend.sent, 'Sent someone'), (Attend.absent, 'Absent')])
          Tile(
            dense: true,
            title: label,
            chevron: false,
            trailing: current == a ? AppIcon(Ic.check, color: ctx.c.primary) : null,
            onTap: () => Navigator.pop(ctx, a),
          ),
      ],
    ),
  ),
);

// ── Social fund ──────────────────────────────────────────────────────────

List<Widget> _social(BuildContext context, Group g, Draft d, MeetingStore store) {
  final cur = g.rules.currency;
  final present = g.members.where((m) => d.here(m.id)).toList();
  return [
    box(
      Section(
        title: 'Paid ${money(g.rules.socialFund)} each',
        trailing: Text('${present.length - d.unpaidSocial.where(d.here).length} of ${present.length}'),
        children: [
          for (final m in present)
            Tile(
              dense: true,
              title: m.name,
              trailing: Toggle(
                value: !d.unpaidSocial.contains(m.id),
                onChanged: (paid) => store.edit((x) => x.copyWith(unpaidSocial: paid ? ({...x.unpaidSocial}..remove(m.id)) : {...x.unpaidSocial, m.id})),
              ),
            ),
        ],
      ),
    ),
    box(
      Section(
        title: 'Given out',
        children: [
          for (final (i, gr) in d.grants.indexed)
            Tile(
              leading: Badge40(text: g.member(gr.memberId).initials),
              title: g.member(gr.memberId).name,
              subtitle: gr.reason,
              trailing: Amount(gr.amount),
              onTap: () async {
                if (await confirm(context, title: 'Remove this?', action: 'Remove', danger: true)) {
                  store.edit((x) => x.copyWith(grants: [...x.grants]..removeAt(i)));
                }
              },
            ),
          Tile(
            leading: const Badge40(icon: Ic.add),
            title: 'Give from the social fund',
            subtitle: '${cur.format(d.socialExpected(g))} in the fund',
            chevron: false,
            onTap: () async {
              final m = await pickMember(context, title: 'Who is it for?', members: g.members);
              if (m == null || !context.mounted) return;
              final gr = await showSheet<Grant>(
                context,
                title: m.firstName,
                builder: (_) => _GrantSheet(member: m, currency: cur, max: d.socialExpected(g)),
              );
              if (gr != null) store.edit((x) => x.copyWith(grants: [...x.grants, gr]));
            },
          ),
        ],
      ),
    ),
  ];
}

class _GrantSheet extends StatefulWidget {
  const _GrantSheet({required this.member, required this.currency, required this.max});
  final Member member;
  final Currency currency;
  final int max;
  @override
  State<_GrantSheet> createState() => _GrantSheetState();
}

class _GrantSheetState extends State<_GrantSheet> {
  final ctl = TextEditingController();
  String? reason;
  static const reasons = ['Funeral', 'Illness', 'Hospital', 'New baby', 'Fire or flood', 'Other'];

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = typedAmount(ctl.text, decimals: widget.currency.decimals) ?? 0;
    final over = v > widget.max;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ChipRow<String>(options: [for (final r in reasons) (r, r)], value: reason, onChanged: (r) => setState(() => reason = r)),
          const SizedBox(height: 24),
          AmountField(controller: ctl, currency: widget.currency, autofocus: false, onChanged: (_) => setState(() {})),
          const SizedBox(height: 6),
          Text(over ? 'The fund holds ${money(widget.max)}' : '', style: context.t.support.copyWith(color: context.c.danger)),
          const SizedBox(height: 16),
          MainButton('Give ${v > 0 ? money(v) : ''}'.trim(), onTap: reason != null && v > 0 && !over ? () => Navigator.pop(context, Grant(widget.member.id, reason!, v)) : null),
        ],
      ),
    );
  }
}

// ── Shares ───────────────────────────────────────────────────────────────

List<Widget> _shares(BuildContext context, Group g, Draft d, MeetingStore store) {
  final present = g.members.where((m) => d.here(m.id)).toList();
  final t = context.t;
  return [
    box(
      Section(
        children: [
          for (final m in present)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 12, 6),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(m.name, style: t.body, maxLines: 1, overflow: TextOverflow.ellipsis),
                        Text('${g.sharesOf(m.id) + (d.shares[m.id] ?? 0)} this cycle', style: t.support, maxLines: 1),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ShareStamps(
                    value: d.shares[m.id] ?? 0,
                    max: g.rules.maxShares,
                    onChanged: (n) => store.edit((x) => x.copyWith(shares: {...x.shares, m.id: n})),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  ];
}

// ── Repayments ───────────────────────────────────────────────────────────

List<Widget> _repay(BuildContext context, Group g, Draft d, MeetingStore store) {
  final cur = g.rules.currency, c = context.c;
  final open = g.loans.where((l) => !l.repaid).toList()..sort((a, b) => a.due.compareTo(b.due));
  return [
    box(
      Section(
        children: [
          for (final l in open)
            () {
              final m = g.member(l.memberId);
              final paid = d.repayments[l.id] ?? 0;
              final late = l.overdueOn(d.date);
              final meetingsLeft = (l.due.difference(l.issued).inDays / (7 * g.rules.everyWeeks)).ceil().clamp(1, 1 << 20);
              final instalment = ((l.total / meetingsLeft).ceil() + 999) ~/ 1000 * 1000;
              return Tile(
                leading: Badge40(text: m.initials, background: paid > 0 ? c.primary : (late ? c.dangerSoft : null), foreground: paid > 0 ? c.onPrimary : (late ? c.onDangerSoft : null)),
                title: m.name,
                subtitle: late ? 'Owes ${money(l.balance)} · overdue' : 'Owes ${money(l.balance)}',
                subtitleColor: late ? c.danger : null,
                trailing: paid > 0 ? Amount(paid) : Text('—', style: context.t.support),
                chevron: false,
                onTap: () async {
                  final v = await askAmount(
                    context,
                    title: '${m.firstName} pays',
                    currency: cur,
                    initial: paid,
                    max: l.balance,
                    quick: [if (instalment < l.balance) ('Instalment ${money(instalment)}', instalment), ('All ${money(l.balance)}', l.balance)],
                  );
                  if (v != null) store.edit((x) => x.copyWith(repayments: {...x.repayments, l.id: v}));
                },
              );
            }(),
        ],
      ),
    ),
  ];
}

// ── Fines ────────────────────────────────────────────────────────────────

List<Widget> _fines(BuildContext context, Group g, Draft d, MeetingStore store) {
  final cur = g.rules.currency;
  final auto = [
    for (final m in g.members)
      if (d.attendance[m.id] == Attend.late) (m, 'Late', g.rules.lateFine) else if (d.attendance[m.id] == Attend.absent) (m, 'Absent', g.rules.absentFine),
  ];
  final others = g.rules.fines.where((f) => f.name != 'Lateness' && f.name != 'Absence').toList();
  return [
    if (auto.isNotEmpty)
      box(
        Section(
          title: 'From the roll call',
          children: [
            for (final (m, why, amount) in auto)
              Tile(
                dense: true,
                title: m.name,
                subtitle: '$why · ${money(amount)}',
                trailing: Toggle(
                  value: !d.waived.contains(m.id),
                  onChanged: (on) => store.edit((x) => x.copyWith(waived: on ? ({...x.waived}..remove(m.id)) : {...x.waived, m.id})),
                ),
              ),
          ],
        ),
      ),
    box(
      Section(
        title: 'Other fines',
        children: [
          for (final (i, f) in d.fines.indexed)
            Tile(
              leading: Badge40(text: g.member(f.memberId).initials),
              title: g.member(f.memberId).name,
              subtitle: f.reason,
              trailing: Amount(f.amount),
              onTap: () async {
                if (await confirm(context, title: 'Remove this fine?', action: 'Remove', danger: true)) {
                  store.edit((x) => x.copyWith(fines: [...x.fines]..removeAt(i)));
                }
              },
            ),
          Tile(
            leading: const Badge40(icon: Ic.add),
            title: 'Add a fine',
            chevron: false,
            onTap: () async {
              final m = await pickMember(context, title: 'Who is fined?', members: g.members);
              if (m == null || !context.mounted) return;
              final f = await showSheet<Fine>(
                context,
                title: m.firstName,
                builder: (_) => _FineSheet(member: m, currency: cur, types: others),
              );
              if (f != null) store.edit((x) => x.copyWith(fines: [...x.fines, f]));
            },
          ),
        ],
      ),
    ),
  ];
}

class _FineSheet extends StatefulWidget {
  const _FineSheet({required this.member, required this.currency, required this.types});
  final Member member;
  final Currency currency;
  final List<FineType> types;
  @override
  State<_FineSheet> createState() => _FineSheetState();
}

class _FineSheetState extends State<_FineSheet> {
  final ctl = TextEditingController();
  String? reason;

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final v = typedAmount(ctl.text, decimals: widget.currency.decimals) ?? 0;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ChipRow<String>(
            options: [for (final f in widget.types) (f.name, f.name), ('Other', 'Other')],
            value: reason,
            onChanged: (r) => setState(() {
              reason = r;
              final t = widget.types.where((f) => f.name == r).firstOrNull;
              if (t != null) ctl.text = amountToType(t.amount, decimals: widget.currency.decimals);
            }),
          ),
          const SizedBox(height: 24),
          AmountField(controller: ctl, currency: widget.currency, autofocus: false, onChanged: (_) => setState(() {})),
          const SizedBox(height: 24),
          MainButton('Fine ${widget.member.firstName}', onTap: reason != null && v > 0 ? () => Navigator.pop(context, Fine(widget.member.id, reason!, v)) : null),
        ],
      ),
    );
  }
}

// ── New loans ────────────────────────────────────────────────────────────

List<Widget> _loans(BuildContext context, WidgetRef ref, Group g, Draft d, MeetingStore store) {
  final cur = g.rules.currency;
  final left = d.expected(g);
  final borrowing = d.loans.map((l) => l.memberId).toSet();
  final using = d.loans.map((l) => l.requestId).toSet();
  final agreed = [
    for (final r in g.loansToGive())
      if (!using.contains(r.id)) r,
  ];
  final asked = [
    for (final r in g.requests)
      if (r.open && r.change is LoanAsk) r,
  ];
  return [
    box(
      Section(
        children: [
          for (final (i, l) in d.loans.indexed)
            Tile(
              leading: Badge40(text: g.member(l.memberId).initials),
              title: g.member(l.memberId).name,
              subtitle: '${money(l.amount + chargeFor(l.amount, g.rules.chargeBp, l.term))} back in ${l.term.label}',
              trailing: Amount(l.amount),
              onTap: () async {
                if (await confirm(context, title: 'Remove this loan?', action: 'Remove', danger: true)) {
                  store.edit((x) => x.copyWith(loans: [...x.loans]..removeAt(i)));
                }
              },
            ),
          Tile(
            leading: const Badge40(icon: Ic.add),
            title: 'Give a loan',
            subtitle: '${cur.format(left)} in the box',
            chevron: false,
            onTap: left <= 0
                ? null
                : () async {
                    int cap(Member m) => g.loanCap(m.id, available: left);
                    final m = await pickMember(
                      context,
                      title: 'Who is borrowing?',
                      members: g.members,
                      subtitle: (m) => 'Up to ${money(cap(m))}',
                      blocked: (m) => !d.here(m.id)
                          ? 'Not here today'
                          : g.openLoanOf(m.id) != null
                          ? 'Still repaying a loan'
                          : borrowing.contains(m.id)
                          ? 'Already borrowing today'
                          : cap(m) <= 0
                          ? 'No savings yet'
                          : null,
                    );
                    if (m == null || !context.mounted) return;
                    final n = await showSheet<NewLoan>(
                      context,
                      title: 'Loan to ${m.firstName}',
                      builder: (_) => LoanSheet(group: g, member: m, cap: cap(m), date: d.date),
                    );
                    if (n == null || !context.mounted) return;
                    if (g.gateFor(LoanAsk(n.memberId, n.amount, n.term)) == null) {
                      store.edit((x) => x.copyWith(loans: [...x.loans, n]));
                    } else {
                      ref.read(groupProvider.notifier).askLoan(n.memberId, n.amount, n.term);
                      tell(context, 'Sent for agreement. It shows here to give once agreed.');
                    }
                  },
          ),
        ],
      ),
    ),
    if (agreed.isNotEmpty || asked.isNotEmpty)
      box(
        Section(
          title: 'Agreed between meetings',
          children: [
            for (final r in agreed)
              Builder(
                builder: (context) {
                  final a = r.change as LoanAsk, m = g.member(a.memberId);
                  final blocked = !d.here(m.id) ? 'Not here today' : (a.amount > left ? 'Not enough in the box' : null);
                  return Tile(
                    leading: Avatar(initials: m.initials, photo: m.identity.photo),
                    title: m.name,
                    subtitle: blocked ?? '${a.term.label} · agreed ${dayShort(r.decided!)}',
                    subtitleColor: blocked == null ? null : context.c.danger,
                    trailing: SmallButton(
                      'Give ${moneyShort(a.amount)}',
                      filled: true,
                      onTap: blocked != null
                          ? null
                          : () => store.edit(
                              (x) => x.copyWith(
                                loans: [
                                  ...x.loans,
                                  NewLoan(a.memberId, a.amount, a.term, requestId: r.id),
                                ],
                              ),
                            ),
                    ),
                  );
                },
              ),
            for (final r in asked)
              Tile(
                leading: Badge40(icon: Ic.clock, background: context.c.brass, foreground: context.c.onBrass),
                title: g.member((r.change as LoanAsk).memberId).name,
                subtitle: 'Waiting · ${standing(g, r)}',
                trailing: Amount((r.change as LoanAsk).amount),
                onTap: () => openRequest(context, r.id),
              ),
          ],
        ),
      ),
  ];
}

/// How much and for how long. In a meeting it gives the loan, or asks for agreement when the group
/// requires it for that amount; between meetings ([asking]) it asks for the loan.
class LoanSheet extends StatefulWidget {
  const LoanSheet({super.key, required this.group, required this.member, required this.cap, required this.date, this.asking = false});
  final Group group;
  final Member member;
  final int cap;
  final DateTime date;
  final bool asking;
  @override
  State<LoanSheet> createState() => LoanSheetState();
}

class LoanSheetState extends State<LoanSheet> {
  final ctl = TextEditingController();
  late Term term = _fit(const Term(12), widget.group.rules.maxTerm);

  static Term _fit(Term t, Term? max) => max == null || t.days <= max.days ? t : max;

  @override
  void dispose() {
    ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.group, cur = g.rules.currency, c = context.c, t = context.t;
    final v = typedAmount(ctl.text, decimals: cur.decimals) ?? 0;
    final over = v > widget.cap;
    final charge = chargeFor(v, g.rules.chargeBp, term);
    final max = g.rules.maxTerm;
    final tooLong = max != null && term.days > max.days;
    final gate = g.gateFor(LoanAsk(widget.member.id, v, term));
    final label = widget.asking
        ? (v > 0 ? 'Ask for ${money(v)}' : 'Ask for a loan')
        : gate == null
        ? 'Give loan'
        : 'Ask ${gate.need == 0 ? 'members to vote' : '${gate.need} to agree'}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          AmountField(controller: ctl, currency: cur, onChanged: (_) => setState(() {})),
          const SizedBox(height: 6),
          Text(over ? 'More than ${money(widget.cap)}, the most ${widget.member.firstName} can borrow' : 'Up to ${money(widget.cap)}', style: t.support.copyWith(color: over ? c.danger : null)),
          const SizedBox(height: 24),
          Text('Pays back over', style: t.label),
          const SizedBox(height: 8),
          TermPicker(
            value: term,
            presets: [
              for (final p in const [Term(4), Term(8), Term(12), Term(6, TermUnit.months)])
                if (max == null || p.days <= max.days) p,
            ],
            onChanged: (x) => setState(() => term = x),
          ),
          if (tooLong) ...[const SizedBox(height: 6), Text('Longer than the group\u2019s limit of ${max.label}', style: t.support.copyWith(color: c.danger))],
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: context.ios ? c.raised : c.card, borderRadius: BorderRadius.circular(16)),
            child: Column(
              children: [
                _Line('Service charge', '${pct(g.rules.chargeBp)} × ${plural(term.months, 'month')}', money(charge)),
                const SizedBox(height: 8),
                _Line('Pays back', 'by ${day(term.endFrom(widget.date))}', money(v + charge), strong: true),
              ],
            ),
          ),
          if (gate != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                AppIcon(Ic.approval, size: 18, color: c.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${gate.above > 0 ? 'Over ${money(gate.above)}, ' : ''}${gate.vote ? 'members vote on it' : '${gate.need} other ${gate.who.one(gate.need)} must agree'} before it\u2019s given.',
                    style: t.support,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          MainButton(label, onTap: v > 0 && !over && !tooLong ? () => Navigator.pop(context, NewLoan(widget.member.id, v, term)) : null),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.note, this.value, {this.strong = false});
  final String label, note, value;
  final bool strong;
  @override
  Widget build(BuildContext context) {
    final t = context.t;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(label, style: strong ? t.headline : t.body),
        const SizedBox(width: 8),
        Expanded(
          child: Text(note, style: t.support, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
        Text(value, style: t.amount),
      ],
    );
  }
}

// ── Close the box ────────────────────────────────────────────────────────

List<Widget> _close(BuildContext context, Group g, Draft d, MeetingStore store) {
  final cur = g.rules.currency, c = context.c, t = context.t;
  final expected = d.expected(g);
  final diff = d.counted == null ? null : d.counted! - expected;
  final holders = _keyHolders(g);
  return [
    box(
      Section(
        title: 'The loan fund bag',
        children: [
          Tile(dense: true, title: 'Should hold', trailing: Amount(expected)),
          Tile(
            dense: true,
            title: 'Counted',
            subtitle: diff == null
                ? null
                : diff == 0
                ? 'It matches'
                : diff < 0
                ? '${money(-diff)} short'
                : '${money(diff)} over',
            subtitleColor: diff == null ? null : (diff == 0 ? c.primary : c.danger),
            trailing: d.counted == null ? Text('Count', style: t.amount.copyWith(color: c.primary)) : Amount(d.counted!),
            chevron: false,
            onTap: () async {
              final v = await askAmount(context, title: 'Counted', currency: cur, initial: d.counted, quick: [('It matches', expected)]);
              if (v != null) store.edit((x) => x.copyWith(counted: () => v));
            },
          ),
        ],
      ),
    ),
    box(
      Section(
        title: 'The social fund bag',
        children: [Tile(dense: true, title: 'Should hold', trailing: Amount(d.socialExpected(g)))],
      ),
    ),
    if (holders.isNotEmpty)
      box(
        Section(
          title: 'Lock the box',
          trailing: Text('${d.keys.length} of ${holders.length}'),
          children: [
            for (final m in holders)
              () {
                final locked = d.keys.contains(m.id);
                return Tile(
                  leading: Badge40(icon: locked ? Ic.lock : Ic.key, background: locked ? c.brass : null, foreground: locked ? c.onBrass : null),
                  title: m.name,
                  subtitle: locked ? 'Locked' : (d.here(m.id) ? 'Key holder' : 'Not here'),
                  chevron: false,
                  trailing: AppIcon(Ic.lock, on: locked, color: locked ? c.primary : c.line),
                  onTap: () {
                    tick();
                    store.edit((x) => x.copyWith(keys: locked ? ({...x.keys}..remove(m.id)) : {...x.keys, m.id}));
                  },
                );
              }(),
          ],
        ),
      ),
  ];
}
