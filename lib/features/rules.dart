import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../domain/access.dart';
import '../domain/approval.dart';
import '../domain/ledger.dart';
import '../domain/model.dart';
import '../ui/inputs.dart';
import 'approvals.dart';
import '../ui/kit.dart';
import 'sidebar.dart';
import '../ui/theme.dart';
import 'look.dart';

/// The group's settings: who is signed in, the group's look and access, the audit trail, and the
/// constitution. Each line opens what it sets; officers without rights to change it see it read-only.
class RulesScreen extends ConsumerWidget {
  const RulesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final r = g.rules, cur = r.currency;
    final store = ref.read(groupProvider.notifier);
    final canEdit = ref.watch(canProvider(Perm.editRules));
    final admin = ref.watch(isAdminProvider);
    final me = ref.watch(meProvider);
    final c = context.c;
    Future<void> amount(String title, int value, Rules Function(int) set) async {
      if (!canEdit) return;
      final v = await askAmount(context, title: title, currency: cur, initial: value, allowZero: false);
      if (v != null && context.mounted) afterAsk(context, store.setRules(set(v)));
    }

    Future<void> pick<T>(String title, List<(T, String)> options, T value, Rules Function(T) set) async {
      if (!canEdit) return;
      final v = await showSheet<T>(
        context,
        title: title,
        builder: (ctx) => Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Section(
            children: [
              for (final (o, label) in options)
                Tile(
                  dense: true,
                  title: label,
                  chevron: false,
                  trailing: o == value ? AppIcon(Ic.check, color: ctx.c.primary) : null,
                  onTap: () => Navigator.pop(ctx, o),
                ),
            ],
          ),
        ),
      );
      if (v != null && context.mounted) afterAsk(context, store.setRules(set(v)));
    }

    Future<void> fine(Rules r, FineType? f) async {
      if (!canEdit) return;
      final taken = {
        for (final x in r.fines)
          if (x != f) x.name.toLowerCase(),
      };
      final v = await showSheet<(FineType?,)>(
        context,
        title: f == null ? 'New fine' : f.name,
        builder: (_) => _FineTypeSheet(fine: f, currency: cur, taken: taken),
      );
      if (v == null || !context.mounted) return;
      final (next,) = v;
      final list = [
        for (final x in r.fines)
          if (x != f) x else ?next,
        if (f == null) ?next,
      ];
      afterAsk(context, store.setRules(r.copyWith(fines: list)));
    }

    Future<void> longest(Rules r) async {
      if (!canEdit) return;
      const other = Term(0);
      final v = await showSheet<Term>(
        context,
        title: 'Longest loan',
        builder: (ctx) => Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Section(
            children: [
              for (final (o, label) in [
                (null, 'No limit'),
                for (final t in const [Term(4), Term(8), Term(12), Term(6, TermUnit.months), Term(12, TermUnit.months)]) (t, t.label),
                (other, 'Other…'),
              ])
                Tile(
                  dense: true,
                  title: label,
                  chevron: false,
                  trailing: o == r.maxTerm ? AppIcon(Ic.check, color: ctx.c.primary) : null,
                  onTap: () => Navigator.pop(ctx, o ?? const Term(-1)),
                ),
            ],
          ),
        ),
      );
      if (v == null || !context.mounted) return;
      if (v == other) {
        final t = await askTerm(context, initial: r.maxTerm ?? const Term(12), title: 'Longest loan');
        if (t != null && context.mounted) afterAsk(context, store.setRules(r.copyWith(maxTerm: () => t)));
      } else {
        afterAsk(context, store.setRules(r.copyWith(maxTerm: () => v.count < 0 ? null : v)));
      }
    }

    return AppPage(
      title: 'Settings',
      slivers: [
        box(PendingChanges(act: Act.rules)),
        if (me != null)
          box(
            Section(
              children: [
                Tile(
                  leading: Avatar(initials: me.initials, photo: me.identity.photo),
                  title: me.name,
                  subtitle: 'Signed in · ${me.level.label}',
                  trailing: g.id == 'demo' ? Text('View as', style: context.t.body.copyWith(color: c.primary)) : null,
                  chevron: false,
                  onTap: g.id == 'demo'
                      ? () async {
                          final m = await pickMember(context, title: 'See the app as', members: g.members, subtitle: (m) => [m.level.label, ?m.title].join(' · '));
                          if (m != null) ref.read(sessionProvider.notifier).signIn(m.id);
                        }
                      : null,
                ),
              ],
            ),
          ),
        box(
          Section(
            title: 'Group',
            children: [
              if (admin) Tile(leading: GroupMark(size: 40), title: 'Name, colours and logo', onTap: () => openPage(context, 'look')),
              if (admin)
                Tile(
                  leading: const Badge40(icon: Ic.shield),
                  title: 'Who can see what',
                  subtitle: '${g.members.where((m) => m.level == Level.admin).length} admin · ${g.members.where((m) => m.level == Level.officer).length} officers',
                  onTap: () => openPage(context, 'access'),
                ),
              Tile(
                leading: const Badge40(icon: Ic.approval),
                title: 'Who must agree',
                subtitle: 'Approvals and votes',
                onTap: () => openPage(context, 'approvals-setup'),
              ),
              if (ref.watch(canProvider(Perm.auditTrail)))
                Tile(
                  leading: const Badge40(icon: Ic.history),
                  title: 'Audit trail',
                  subtitle: '${g.audit.length} entries',
                  onTap: () => openPage(context, 'audit'),
                ),
            ],
          ),
        ),
        box(
          Section(
            title: 'Shares',
            children: [
              Tile(
                dense: true,
                title: 'A share costs',
                trailing: Amount(r.shareValue),
                onTap: () => amount('A share costs', r.shareValue, (v) => r.copyWith(shareValue: v)),
              ),
              Tile(
                dense: true,
                title: 'Most a member buys',
                trailing: Text(plural(r.maxShares, 'share')),
                onTap: () => pick('Most a member buys', [for (var i = 1; i <= 10; i++) (i, plural(i, 'share'))], r.maxShares, (v) => r.copyWith(maxShares: v)),
              ),
            ],
          ),
        ),
        box(
          Section(
            title: 'Social fund',
            children: [
              Tile(
                dense: true,
                title: 'Each meeting',
                trailing: Amount(r.socialFund),
                onTap: () => amount('Social fund each meeting', r.socialFund, (v) => r.copyWith(socialFund: v)),
              ),
            ],
          ),
        ),
        box(
          Section(
            title: 'Loans',
            children: [
              Tile(
                dense: true,
                title: 'Service charge',
                trailing: Text('${pct(r.chargeBp)} a month'),
                onTap: () => pick(
                  'Service charge a month',
                  [
                    for (final bp in [300, 500, 1000, 1500, 2000]) (bp, pct(bp)),
                  ],
                  r.chargeBp,
                  (v) => r.copyWith(chargeBp: v),
                ),
              ),
              Tile(
                dense: true,
                title: 'Borrow up to',
                trailing: Text('${r.loanTimes}× savings'),
                onTap: () => pick(
                  'Borrow up to',
                  [
                    for (final x in [1, 2, 3, 4, 5]) (x, '$x× savings'),
                  ],
                  r.loanTimes,
                  (v) => r.copyWith(loanTimes: v),
                ),
              ),
              Tile(dense: true, title: 'Longest loan', trailing: Text(r.maxTerm?.label ?? 'No limit'), onTap: () => longest(r)),
              Tile(
                dense: true,
                title: 'Loans given',
                trailing: Text(r.loanEvery == 1 ? 'Every meeting' : 'Every ${_nth(r.loanEvery)} meeting'),
                onTap: () => pick('Loans given', [(1, 'Every meeting'), (2, 'Every 2nd meeting'), (4, 'Every 4th meeting')], r.loanEvery, (v) => r.copyWith(loanEvery: v)),
              ),
            ],
          ),
        ),
        box(
          Section(
            title: 'Fines',
            children: [
              Tile(
                dense: true,
                title: 'Late',
                trailing: Amount(r.lateFine),
                onTap: () => amount('Fine for lateness', r.lateFine, (v) => r.copyWith(lateFine: v)),
              ),
              Tile(
                dense: true,
                title: 'Absent',
                trailing: Amount(r.absentFine),
                onTap: () => amount('Fine for absence', r.absentFine, (v) => r.copyWith(absentFine: v)),
              ),
              for (final f in r.fines.where((f) => f.isOther)) Tile(dense: true, title: f.name, trailing: Amount(f.amount), onTap: canEdit ? () => fine(r, f) : null),
              if (canEdit)
                Tile(
                  dense: true,
                  title: 'Add a fine',
                  trailing: AppIcon(Ic.add, color: c.primary),
                  chevron: false,
                  onTap: () => fine(r, null),
                ),
            ],
          ),
        ),
        box(
          Section(
            title: 'Meetings',
            children: [
              Tile(
                dense: true,
                title: 'Meets on',
                trailing: Text(r.everyWeeks == 1 ? weekdayName(r.weekday) : 'Every ${r.everyWeeks} weeks'),
                onTap: () => pick('Meets on', [for (var d = 1; d <= 7; d++) (d, weekdayName(d))], r.weekday, (v) => r.copyWith(weekday: v)),
              ),
              Tile(dense: true, title: 'Cycle', subtitle: 'Began ${day(g.cycle.start)}', trailing: Text(plural(r.cycleWeeks, 'week'))),
              Tile(dense: true, title: 'Share-out', trailing: Text(day(g.cycleEnd))),
              Tile(dense: true, title: 'Currency', trailing: Text(cur.code)),
            ],
          ),
        ),
        if (g.id == 'demo')
          box(
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 32, 16, 0),
              child: MainButton(
                'Leave the practice group',
                tone: true,
                onTap: () async {
                  if (await confirm(context, title: 'Leave the practice group?', action: 'Leave')) {
                    ref.read(meetingProvider.notifier).discard();
                    store.leave();
                  }
                },
              ),
            ),
          ),
      ],
    );
  }
}

String _nth(int n) => switch (n) {
  2 => '2nd',
  3 => '3rd',
  _ => '${n}th',
};

/// Adds, changes or removes one of the group's own fines. Pops (null,) to remove it.
class _FineTypeSheet extends StatefulWidget {
  const _FineTypeSheet({required this.fine, required this.currency, required this.taken});
  final FineType? fine;
  final Currency currency;
  final Set<String> taken;
  @override
  State<_FineTypeSheet> createState() => _FineTypeSheetState();
}

class _FineTypeSheetState extends State<_FineTypeSheet> {
  late final name = TextEditingController(text: widget.fine?.name ?? '');
  late final amount = TextEditingController(text: widget.fine == null ? '' : amountToType(widget.fine!.amount, decimals: widget.currency.decimals));

  @override
  void dispose() {
    name.dispose();
    amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = name.text.trim(), v = typedAmount(amount.text, decimals: widget.currency.decimals) ?? 0;
    final clash = widget.taken.contains(n.toLowerCase()) || n.toLowerCase() == 'lateness' || n.toLowerCase() == 'absence';
    final ok = n.isNotEmpty && v > 0 && !clash && FineType(n, v) != widget.fine;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Field(label: 'What it\u2019s for', hint: 'Phone ringing', controller: name, autofocus: widget.fine == null, maxLength: 40, onChanged: (_) => setState(() {})),
          if (clash && n.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('The group already has this fine.', style: context.t.support.copyWith(color: context.c.danger)),
            ),
          const SizedBox(height: 16),
          AmountField(controller: amount, currency: widget.currency, autofocus: false, onChanged: (_) => setState(() {})),
          const SizedBox(height: 24),
          MainButton(widget.fine == null ? 'Add fine' : 'Save', onTap: ok ? () => Navigator.pop(context, (FineType(n, v),)) : null),
          if (widget.fine != null) ...[const SizedBox(height: 12), MainButton('Remove this fine', danger: true, tone: true, onTap: () => Navigator.pop(context, (null,)))],
        ],
      ),
    );
  }
}
