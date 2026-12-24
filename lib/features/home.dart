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
import '../ui/inputs.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'approvals.dart';
import 'sidebar.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final today = ref.watch(todayProvider);
    final cur = g.rules.currency;
    final overdue = g.overdueOn(today);
    final out = ShareOut(g);
    final c = context.c;
    final me = ref.watch(meProvider);
    bool can(Perm p) => ref.watch(canProvider(p));
    final totals = can(Perm.groupTotals), allLoans = can(Perm.everyoneLoans), records = can(Perm.meetingRecords);
    final myLoan = me == null ? null : g.openLoanOf(me.id);
    return AppPage(
      title: g.name,
      large: true,
      lead: Lead.none,
      actions: [if (!hasSidebar(context)) BarAction(icon: Ic.settings, tooltip: 'Settings', onTap: () => context.push('/rules'))],
      slivers: [
        if (totals)
          box(
            SummaryCard(
              hero: true,
              label: 'Group fund',
              value: cur.format(g.loanFund + g.onLoan),
              children: [
                Figures(onHero: true, items: [('In the box', money(g.loanFund)), ('Out on loan', money(g.onLoan))]),
              ],
            ),
          )
        else if (me != null)
          box(
            SummaryCard(
              hero: true,
              label: 'Your savings',
              value: cur.format(g.savingsOf(me.id)),
              children: [
                Figures(onHero: true, items: [('Shares', '${g.sharesOf(me.id)}'), ('You owe', money(myLoan?.balance ?? 0))]),
              ],
            ),
          ),
        box(const Gap(12)),
        if (me != null && g.waitingFor(me.id).isNotEmpty)
          box(
            Section(
              title: 'Waiting for you',
              trailing: Text('${g.waitingFor(me.id).length}'),
              children: [
                for (final r in g.waitingFor(me.id).take(2))
                  Tile(
                    leading: Badge40(icon: iconFor(r), background: c.mint, foreground: c.onMint),
                    title: r.title,
                    subtitle: '${standing(g, r)} · ${r.isVote ? 'vote' : 'asked'} by ${g.member(r.by).firstName}',
                    onTap: () => openRequest(context, r.id),
                  ),
                if (g.waitingFor(me.id).length > 2) Tile(dense: true, title: 'See all ${g.waitingFor(me.id).length}', onTap: () => openPage(context, 'approvals')),
              ],
            ),
          ),
        if (me != null && g.waitingFor(me.id).isNotEmpty) box(const Gap(4)),
        box(const _NextMeeting()),
        if (me != null && totals) box(const Gap(4)),
        if (me != null && totals)
          box(
            Section(
              children: [
                Tile(
                  leading: Avatar(initials: me.initials, photo: me.identity.photo),
                  title: 'Your passbook',
                  subtitle: '${plural(g.sharesOf(me.id), 'share')}${myLoan == null ? '' : ' · owes ${money(myLoan.balance)}'}',
                  trailing: Amount(g.savingsOf(me.id)),
                  onTap: () => context.go('/members/${me.id}'),
                ),
              ],
            ),
          ),
        if (allLoans && overdue.isNotEmpty)
          box(
            Section(
              title: 'Overdue',
              children: [
                for (final l in overdue)
                  Tile(
                    leading: Badge40(text: g.member(l.memberId).initials, background: c.dangerSoft, foreground: c.onDangerSoft),
                    title: g.member(l.memberId).name,
                    subtitle: 'Was due ${day(l.due)}',
                    subtitleColor: c.danger,
                    trailing: Amount(l.balance),
                    onTap: () => context.go('/loans/${l.id}'),
                  ),
              ],
            ),
          ),
        box(
          Section(
            title: 'Cycle ${g.cycle.number}',
            trailing: Text('Week ${g.week.clamp(1, g.rules.cycleWeeks)} of ${g.rules.cycleWeeks}'),
            children: [
              _CycleBar(group: g),
              if (totals)
                Tile(
                  leading: const Badge40(icon: Ic.pie),
                  title: 'Share-out',
                  subtitle: 'A share is worth ${money(out.perShare.floor())}',
                  trailing: Text('+${(out.growth * 100).toStringAsFixed(0)}%', style: context.t.amount.copyWith(color: c.primary)),
                  onTap: () => context.push('/shareout'),
                ),
              if (totals)
                Tile(
                  leading: const Badge40(icon: Ic.heart),
                  title: 'Social fund',
                  subtitle: 'For members in need',
                  trailing: Amount(g.socialFund),
                ),
              Tile(
                leading: const Badge40(icon: Ic.approval),
                title: 'Approvals and votes',
                subtitle: switch (g.requests.where((r) => r.open).length) {
                  0 => 'Nothing waiting',
                  final n => '$n waiting',
                },
                onTap: () => openPage(context, 'approvals'),
              ),
              if (records)
                Tile(
                  leading: const Badge40(icon: Ic.meetings),
                  title: 'Meetings',
                  subtitle: plural(g.meetingsHeld, 'meeting') + (g.meetings.isEmpty ? '' : ' · last ${dayShort(g.meetings.last.date)}'),
                  onTap: () => context.go('/meetings'),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _CycleBar extends StatelessWidget {
  const _CycleBar({required this.group});
  final Group group;
  @override
  Widget build(BuildContext context) {
    final g = group, t = context.t;
    final done = (g.meetingsHeld / g.rules.cycleWeeks * g.rules.everyWeeks).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Bar(value: done),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(child: Text('Began ${dayShort(g.cycle.start)}', style: t.label)),
              Text('Share-out ${dayShort(g.cycleEnd)}', style: t.label),
            ],
          ),
        ],
      ),
    );
  }
}

/// The meeting to hold next, or the one being held.
class _NextMeeting extends ConsumerWidget {
  const _NextMeeting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final draft = ref.watch(meetingProvider);
    final today = ref.watch(todayProvider);
    final c = context.c, t = context.t;
    final runs = ref.watch(canProvider(Perm.runMeetings));
    final date = draft?.date ?? g.nextMeetingDate;
    final number = draft?.number ?? g.nextMeetingNumber;
    final loanMeeting = draft?.loanMeeting ?? g.nextIsLoanMeeting;
    final days = date.difference(today).inDays;
    final whenText = switch (days) {
      0 => 'Today',
      1 => 'Tomorrow',
      < 0 => dayLong(date),
      _ => dayLong(date),
    };
    final sub = draft != null ? 'Meeting $number · in progress' : 'Meeting $number${days > 1 ? ' · in $days days' : ''}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: context.ios ? c.raised : c.card, borderRadius: BorderRadius.circular(context.ios ? 20 : 28)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Badge40(icon: Ic.calendar, background: c.brass, foreground: c.onBrass),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(whenText, style: t.headline, maxLines: 1, overflow: TextOverflow.ellipsis),
                      Text(sub, style: t.support, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
                if (loanMeeting) ...[const SizedBox(width: 8), const Pill('Loans', tone: Tone.warn)],
              ],
            ),
            if (runs) ...[
              const SizedBox(height: 20),
              MainButton(
                draft == null ? 'Start meeting' : 'Continue meeting',
                onTap: () {
                  ref.read(meetingProvider.notifier).start(g);
                  context.push('/meeting');
                },
              ),
              if (draft != null) ...[const SizedBox(height: 12), _DraftProgress(draft: draft, group: g)],
            ],
          ],
        ),
      ),
    );
  }
}

class _DraftProgress extends StatelessWidget {
  const _DraftProgress({required this.draft, required this.group});
  final Draft draft;
  final Group group;
  @override
  Widget build(BuildContext context) {
    final steps = draft.steps(group);
    final at = draft.step.clamp(0, steps.length - 1);
    return Row(
      children: [
        Expanded(
          child: StepBar(count: steps.length, index: at),
        ),
        const SizedBox(width: 12),
        Text(steps[at].label, style: context.t.label),
      ],
    );
  }
}
