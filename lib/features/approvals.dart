import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../core/format.dart';
import '../core/money.dart';
import '../data/store.dart';
import '../domain/access.dart';
import '../domain/approval.dart';
import '../domain/ledger.dart';
import '../domain/model.dart';
import '../ui/inputs.dart';
import '../ui/kit.dart';
import '../ui/theme.dart';
import 'sidebar.dart';

/// Tells the person what became of a step that may have needed others to agree.
void afterAsk(BuildContext context, bool done, {String? doneText}) {
  if (!done) {
    tell(context, 'Sent for agreement. It takes effect once enough people agree.');
  } else if (doneText != null) {
    tell(context, doneText);
  }
}

Ic iconFor(Request r) => switch (r.change) {
  LevelChange() || AccessChange() => Ic.shield,
  RulesChange() || LookChange() || ApprovalsChange() => Ic.gavel,
  NewMember() => Ic.person,
  LoanAsk() => Ic.loans,
  Motion() => Ic.vote,
};

/// One line on where a request stands: "1 of 2 agreed", "11 of 20 voted", "Agreed 28 Nov".
String standing(Group g, Request r) {
  return switch (r.outcome) {
    Outcome.waiting => r.isVote ? '${r.answers.length} of ${g.members.length} voted · ${r.yes} yes' : '${r.yes} of ${g.needed(r)} agreed',
    Outcome.agreed => '${r.isVote ? 'Passed' : 'Agreed'} ${dayShort(r.decided!)}',
    Outcome.refused => '${r.isVote ? 'Did not pass' : 'Turned down'} ${dayShort(r.decided!)}',
    Outcome.withdrawn => 'Withdrawn ${dayShort(r.decided!)}',
  };
}

void openRequest(BuildContext context, String id) => hasSidebar(context) ? context.go('/desk/approvals/$id') : context.push('/approvals/$id');

/// Everything waiting for agreement, votes, and what was decided.
class ApprovalsScreen extends ConsumerWidget {
  const ApprovalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final me = ref.watch(meProvider)!;
    final admin = ref.watch(isAdminProvider);
    final canVote = admin || ref.watch(canProvider(Perm.runMeetings));
    final mine = g.waitingFor(me.id);
    final open = [
      for (final r in g.requests.reversed)
        if (r.open && !mine.contains(r)) r,
    ];
    final done = [
      for (final r in g.requests.reversed)
        if (!r.open) r,
    ].take(8).toList();
    Widget row(Request r) => _RequestTile(group: g, request: r, onTap: () => openRequest(context, r.id));
    return AppPage(
      title: 'Approvals',
      large: true,
      actions: [if (canVote) BarAction(icon: Ic.add, tooltip: 'Start a vote', onTap: () => startVote(context, ref))],
      slivers: [
        if (mine.isNotEmpty) box(Section(title: 'Waiting for you', trailing: Text('${mine.length}'), children: [for (final r in mine) row(r)])),
        if (open.isNotEmpty) box(Section(title: 'Waiting for others', children: [for (final r in open) row(r)])),
        if (mine.isEmpty && open.isEmpty)
          box(
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 40, 32, 8),
              child: Column(
                children: [
                  Badge40(icon: Ic.approval, size: 64, background: context.c.mint, foreground: context.c.onMint),
                  const SizedBox(height: 16),
                  Text('Nothing is waiting', style: context.t.headline),
                  const SizedBox(height: 4),
                  Text('Steps that need others to agree, and votes, show here.', style: context.t.support, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        if (done.isNotEmpty) box(Section(title: 'Decided', children: [for (final r in done) row(r)])),
        box(
          Section(
            footer: 'No one can agree to their own request. Every request and answer is kept in the audit trail.',
            children: [
              Tile(
                leading: const Badge40(icon: Ic.shield),
                title: 'Who must agree',
                subtitle: _setupLine(g),
                onTap: () => openPage(context, 'approvals-setup'),
              ),
            ],
          ),
        ),
        box(const Gap(32)),
      ],
    );
  }

  static String _setupLine(Group g) {
    final n = Act.values.where((a) => !g.approvals.of(a).alone).length;
    return n == 0 ? 'Anyone with the right can act alone' : '${plural(n, 'kind')} of step need others to agree';
  }
}

class _RequestTile extends StatelessWidget {
  const _RequestTile({required this.group, required this.request, required this.onTap});
  final Group group;
  final Request request;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final r = request, c = context.c;
    final (tone, label) = switch (r.outcome) {
      Outcome.waiting => (null, null),
      Outcome.agreed => (Tone.good, r.isVote ? 'Passed' : 'Agreed'),
      Outcome.refused => (Tone.bad, r.isVote ? 'Failed' : 'No'),
      Outcome.withdrawn => (Tone.neutral, 'Withdrawn'),
    };
    final asker = group.member(r.by).firstName;
    return Tile(
      leading: Badge40(icon: iconFor(r), background: r.open ? c.mint : null, foreground: r.open ? c.onMint : null),
      title: r.title,
      subtitle: r.open ? '${standing(group, r)} · ${r.isVote ? 'vote by' : 'asked by'} $asker' : standing(group, r),
      trailing: label == null ? (r.isVote ? const Pill('Vote') : null) : Pill(label, tone: tone!),
      onTap: onTap,
    );
  }
}

Future<void> startVote(BuildContext context, WidgetRef ref) async {
  final q = await showSheet<(String, String)>(context, title: 'Start a vote', builder: (_) => const _VoteSheet());
  if (q == null || !context.mounted) return;
  ref.read(groupProvider.notifier).startVote(q.$1, q.$2);
  tell(context, 'Vote started. Every member can vote in the app.');
}

class _VoteSheet extends StatefulWidget {
  const _VoteSheet();
  @override
  State<_VoteSheet> createState() => _VoteSheetState();
}

class _VoteSheetState extends State<_VoteSheet> {
  final q = TextEditingController(), more = TextEditingController();

  @override
  void dispose() {
    q.dispose();
    more.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Field(label: 'Question', hint: 'Should we…', controller: q, autofocus: true, maxLength: 120, onChanged: (_) => setState(() {})),
        const SizedBox(height: 16),
        Field(label: 'More detail', hint: 'Optional', controller: more, maxLength: 240),
        const SizedBox(height: 12),
        Text('Every member votes yes or no. It passes when more than half of all members say yes.', style: context.t.support),
        const SizedBox(height: 24),
        MainButton('Start vote', onTap: q.text.trim().length < 4 ? null : () => Navigator.pop(context, (q.text.trim(), more.text.trim()))),
      ],
    ),
  );
}

// ── One request ──────────────────────────────────────────────────────────

class RequestScreen extends ConsumerWidget {
  const RequestScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final me = ref.watch(meProvider)!;
    final r = g.requests.where((x) => x.id == id).firstOrNull;
    if (r == null) return const AppPage(title: 'Approval', slivers: []);
    final c = context.c, t = context.t;
    final store = ref.read(groupProvider.notifier);
    final who = g.answerers(r), need = g.needed(r);
    final may = g.mayAnswer(me.id, r);
    final mineAnswer = r.answers[me.id];
    final asker = g.member(r.by);

    Future<void> say(bool yes) async {
      final last = yes && r.yes + 1 >= need;
      final ok = await confirm(
        context,
        title: r.isVote ? 'Vote ${yes ? 'yes' : 'no'}?' : (yes ? 'Agree?' : 'Say no?'),
        body: [r.title, if (last && !r.isVote) 'Yours is the last agreement needed, so this takes effect now.', 'Your answer can\u2019t be changed and is kept in the audit trail.'].join('\n\n'),
        action: r.isVote ? 'Vote ${yes ? 'yes' : 'no'}' : (yes ? 'Agree' : 'Say no'),
        danger: !yes,
      );
      if (ok) store.answer(r.id, yes);
    }

    final status = switch (r.outcome) {
      Outcome.waiting => null,
      Outcome.agreed => (Tone.good, r.isVote ? 'Passed on ${day(r.decided!)}' : 'Agreed on ${day(r.decided!)}'),
      Outcome.refused => (Tone.bad, r.isVote ? 'Did not pass, ${day(r.decided!)}' : 'Turned down on ${day(r.decided!)}'),
      Outcome.withdrawn => (Tone.neutral, 'Withdrawn on ${day(r.decided!)}'),
    };
    final loan = r.change is LoanAsk ? r.change as LoanAsk : null;

    return AppPage(
      title: r.isVote ? 'Vote' : 'Approval',
      slivers: [
        box(
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Badge40(icon: iconFor(r), size: 48, background: c.mint, foreground: c.onMint),
                    const Spacer(),
                    if (status != null) Pill(status.$2, tone: status.$1) else if (r.isVote) const Pill('Vote'),
                  ],
                ),
                const SizedBox(height: 16),
                Text(r.title, style: t.title),
                if (r.detail.isNotEmpty) ...[const SizedBox(height: 6), Text(r.detail, style: t.body.copyWith(color: c.muted))],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Avatar(initials: asker.initials, photo: asker.identity.photo, size: 24),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${r.isVote ? 'Started' : 'Asked'} by ${asker.name} · ${day(r.at)}', style: t.support)),
                  ],
                ),
              ],
            ),
          ),
        ),
        box(_Progress(group: g, request: r)),
        if (loan != null && r.outcome == Outcome.agreed)
          box(
            Section(
              children: [
                Tile(
                  leading: const Badge40(icon: Ic.calendar),
                  title: r.loanId == null ? 'To be given at the next meeting' : 'Given at the meeting',
                  subtitle: r.loanId == null ? day(g.nextMeetingDate) : null,
                  onTap: r.loanId == null ? null : () => context.go('/loans/${r.loanId}'),
                ),
              ],
            ),
          ),
        box(
          Section(
            title: r.isVote ? 'Votes' : 'Who can agree',
            trailing: Text(r.isVote ? '${r.answers.length} of ${who.length}' : _whoLine(r.gate)),
            footer: r.isVote
                ? null
                : [
                    if (r.change.about != null) '${g.member(r.change.about!).firstName} can\u2019t agree to a request about them.',
                    '${asker.firstName} can\u2019t agree to their own request.',
                  ].join(' '),
            children: [
              for (final m
                  in r.isVote
                      ? [
                          for (final m in who)
                            if (r.answers.containsKey(m.id)) m,
                        ]
                      : who)
                Tile(
                  dense: true,
                  leading: Avatar(initials: m.initials, photo: m.identity.photo, size: 36),
                  title: m.id == me.id ? '${m.name} (you)' : m.name,
                  subtitle: [?m.title, m.level.label].join(' · '),
                  trailing: switch (r.answers[m.id]) {
                    true => Pill(r.isVote ? 'Yes' : 'Agreed', tone: Tone.good),
                    false => Pill(r.isVote ? 'No' : 'Said no', tone: Tone.bad),
                    null => Text(r.open ? 'Not yet' : '—', style: t.support),
                  },
                ),
              if (r.isVote && r.answers.length < who.length)
                Tile(
                  dense: true,
                  leading: Badge40(icon: Ic.clock, size: 36),
                  title: r.open ? '${plural(who.length - r.answers.length, 'member')} still to vote' : '${plural(who.length - r.answers.length, 'member')} didn\u2019t vote',
                ),
            ],
          ),
        ),
        box(
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 16, 32, 0),
            child: Row(
              children: [
                AppIcon(Ic.history, size: 16, color: c.muted),
                const SizedBox(width: 8),
                Expanded(child: Text('The request and every answer are in the audit trail.', style: t.label)),
              ],
            ),
          ),
        ),
        box(const Gap(24)),
      ],
      bottom: may
          ? Row(
              children: [
                Expanded(child: MainButton(r.isVote ? 'No' : 'Say no', tone: true, onTap: () => say(false))),
                const SizedBox(width: 12),
                Expanded(child: MainButton(r.isVote ? 'Yes' : 'Agree', onTap: () => say(true))),
              ],
            )
          : r.open && r.by == me.id
          ? MainButton(
              'Withdraw request',
              tone: true,
              onTap: () async {
                if (await confirm(context, title: 'Withdraw this request?', body: 'It stays in the audit trail as withdrawn.', action: 'Withdraw', danger: true)) {
                  store.withdraw(r.id);
                }
              },
            )
          : mineAnswer != null && r.open
          ? _Answered(text: r.isVote ? 'You voted ${mineAnswer ? 'yes' : 'no'}' : (mineAnswer ? 'You agreed' : 'You said no'))
          : null,
    );
  }

  static String _whoLine(Gate g) => g.need == 0 ? '' : '${g.need} needed';
}

class _Answered extends StatelessWidget {
  const _Answered({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AppIcon(Ic.check, size: 18, color: context.c.primary),
        const SizedBox(width: 8),
        Text(text, style: context.t.body.copyWith(color: context.c.muted)),
      ],
    ),
  );
}

/// How far a request has got: agreements against what's needed, or yes and no against a majority.
class _Progress extends StatelessWidget {
  const _Progress({required this.group, required this.request});
  final Group group;
  final Request request;
  @override
  Widget build(BuildContext context) {
    final r = request, g = group, c = context.c, t = context.t;
    final need = g.needed(r);
    final total = r.isVote ? g.members.length : need;
    Widget segment(int n, Color color) => n <= 0
        ? const SizedBox.shrink()
        : Expanded(
            flex: n,
            child: Container(height: 10, color: color),
          );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: context.ios ? c.raised : c.card, borderRadius: BorderRadius.circular(context.ios ? 20 : 28)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(r.isVote ? '${r.yes}' : '${r.yes} of $need', style: t.big),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(r.isVote ? 'yes' : 'agreed', style: t.body.copyWith(color: c.muted)),
                ),
                const Spacer(),
                if (r.isVote)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('${r.no} no', style: t.body.copyWith(color: c.muted)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: Stack(
                children: [
                  Container(height: 10, color: c.line),
                  Row(children: [segment(r.yes, c.primary), segment(r.isVote ? r.no : 0, c.danger), segment(total - r.yes - (r.isVote ? r.no : 0), Colors.transparent)]),
                  if (r.isVote)
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: need / total,
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: Container(width: 2, color: c.text),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              r.isVote
                  ? '$need yes votes pass it: more than half of ${g.members.length} members'
                  : r.gate.need == 1
                  ? 'One other ${r.gate.who.one(1)} must agree'
                  : '${r.gate.need} other ${r.gate.who.one(2)} must agree',
              style: t.support,
            ),
          ],
        ),
      ),
    );
  }
}

// ── Who must agree ───────────────────────────────────────────────────────

class ApprovalSetupScreen extends ConsumerWidget {
  const ApprovalSetupScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final admin = ref.watch(isAdminProvider);
    final me = ref.watch(meProvider)!;
    final waiting = [
      for (final r in g.requests)
        if (r.open && r.change is ApprovalsChange) r,
    ];
    return AppPage(
      title: 'Who must agree',
      slivers: [
        box(
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: _Callout(
              icon: Ic.shield,
              text: g.members.where((m) => m.level == Level.admin).length < 2
                  ? 'Add a second admin so changes to the group can need two people.'
                  : 'No one can agree to their own request. Changing this page needs agreement too.',
            ),
          ),
        ),
        for (final r in waiting)
          box(
            Section(
              children: [
                Tile(
                  leading: const Badge40(icon: Ic.clock),
                  title: 'A change here is waiting',
                  subtitle: standing(g, r),
                  onTap: () => openRequest(context, r.id),
                ),
              ],
            ),
          ),
        box(
          Section(
            title: 'Steps',
            footer: admin ? null : 'Only admins can change this.',
            children: [
              for (final a in Act.values)
                Tile(
                  leading: Badge40(icon: _actIcon(a)),
                  title: a.label,
                  subtitle: gateSummary(g.approvals.of(a), money: money),
                  onTap: admin ? () => _edit(context, ref, g, a, me.id) : null,
                ),
            ],
          ),
        ),
        box(
          Section(
            title: 'Votes',
            footer: 'Admins and anyone who can run meetings can start a vote.',
            children: const [
              Tile(
                dense: true,
                leading: Badge40(icon: Ic.vote),
                title: 'Pass with more than half of all members',
              ),
            ],
          ),
        ),
        box(const Gap(32)),
      ],
    );
  }

  static Ic _actIcon(Act a) => switch (a) {
    Act.access => Ic.shield,
    Act.rules => Ic.gavel,
    Act.members => Ic.person,
    Act.loans => Ic.loans,
  };

  Future<void> _edit(BuildContext context, WidgetRef ref, Group g, Act a, String me) async {
    final gate = await showSheet<Gate>(
      context,
      title: a.label,
      builder: (_) => _GateSheet(group: g, act: a, gate: g.approvals.of(a), me: me),
    );
    if (gate == null || !context.mounted) return;
    final done = ref.read(groupProvider.notifier).setApprovals(g.approvals.with_(a, gate));
    afterAsk(context, done, doneText: 'Saved');
  }
}

class _Callout extends StatelessWidget {
  const _Callout({required this.icon, required this.text});
  final Ic icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final c = context.c;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: c.mint, borderRadius: BorderRadius.circular(context.ios ? 14 : 20)),
      child: Row(
        children: [
          AppIcon(icon, color: c.onMint),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text, style: context.t.support.copyWith(color: c.onMint)),
          ),
        ],
      ),
    );
  }
}

class _GateSheet extends StatefulWidget {
  const _GateSheet({required this.group, required this.act, required this.gate, required this.me});
  final Group group;
  final Act act;
  final Gate gate;
  final String me;
  @override
  State<_GateSheet> createState() => _GateSheetState();
}

class _GateSheetState extends State<_GateSheet> {
  late Gate gate = widget.gate;

  @override
  Widget build(BuildContext context) {
    final g = widget.group, c = context.c, t = context.t;
    final can = g.couldAgree(gate.copyWith(vote: false), by: widget.me);
    final options = <(Gate, String, String?)>[
      (gate.copyWith(need: 0, vote: false), 'No one else', 'Whoever does it decides'),
      for (final n in [1, 2, 3]) (gate.copyWith(need: n, vote: false), '$n other ${n == 1 ? 'person' : 'people'}', can < n ? 'Only $can can agree now' : null),
      (gate.copyWith(vote: true, need: 0), 'A vote of all members', 'Passes with more than half'),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Section(
            title: 'Must agree',
            children: [
              for (final (o, label, note) in options)
                Opacity(
                  opacity: !o.vote && o.need > can ? .45 : 1,
                  child: Tile(
                    dense: true,
                    title: label,
                    subtitle: note,
                    chevron: false,
                    trailing: o.need == gate.need && o.vote == gate.vote ? AppIcon(Ic.check, color: c.primary) : null,
                    onTap: !o.vote && o.need > can ? null : () => setState(() => gate = o),
                  ),
                ),
            ],
          ),
          if (gate.need > 0) ...[
            Padding(
              padding: EdgeInsets.fromLTRB(context.ios ? 20 : 32, 20, 20, 8),
              child: Text('Who can agree', style: t.section),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Choice<Who>(
                options: const [(Who.admins, 'Admins'), (Who.officers, 'Officers'), (Who.everyone, 'Anyone')],
                value: gate.who,
                onChanged: (w) => setState(() {
                  final most = g.couldAgree(gate.copyWith(who: w), by: widget.me);
                  gate = gate.copyWith(who: w, need: gate.need > most ? most : gate.need);
                }),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(32, 8, 32, 0),
              child: Text(switch (gate.who) {
                Who.admins => 'Other admins',
                Who.officers => 'Officers and admins',
                Who.everyone => 'Any member',
              }, style: t.label),
            ),
          ],
          if (widget.act == Act.loans && !gate.alone)
            Section(
              children: [
                Tile(
                  dense: true,
                  title: 'For loans over',
                  trailing: Text(gate.above == 0 ? 'Every loan' : money(gate.above)),
                  onTap: () async {
                    final v = await askAmount(context, title: 'Loans over', currency: g.rules.currency, initial: gate.above, note: '0 means every loan');
                    if (v != null) setState(() => gate = gate.copyWith(above: v));
                  },
                ),
              ],
            ),
          const SizedBox(height: 24),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: MainButton('Save', onTap: gate == widget.gate ? null : () => Navigator.pop(context, gate)),
          ),
        ],
      ),
    );
  }
}

/// A line at the top of a settings screen when changes made there are still waiting for agreement.
class PendingChanges extends ConsumerWidget {
  const PendingChanges({super.key, required this.act});
  final Act act;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = ref.watch(groupProvider)!;
    final waiting = [
      for (final r in g.requests)
        if (r.open && r.change.act == act) r,
    ];
    if (waiting.isEmpty) return const SizedBox.shrink();
    return Section(
      children: [
        Tile(
          leading: Badge40(icon: Ic.clock, background: context.c.brass, foreground: context.c.onBrass),
          title: waiting.length == 1 ? waiting.first.title : '${waiting.length} changes waiting for agreement',
          subtitle: waiting.length == 1 ? 'Waiting · ${standing(g, waiting.first)}' : 'They take effect once agreed',
          onTap: () => waiting.length == 1 ? openRequest(context, waiting.first.id) : openPage(context, 'approvals'),
        ),
      ],
    );
  }
}
