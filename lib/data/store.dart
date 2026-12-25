/// App state: the group on this phone, who is signed in, and the meeting being held. Kept in memory for
/// the design pass; a local database and sync take its place without the screens changing.
///
/// Every change to the group's records goes through [GroupStore], and each one adds an entry to the
/// audit trail. Nothing here edits or removes an entry.
library;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/format.dart';
import '../core/money.dart';
import '../domain/access.dart';
import '../domain/approval.dart';
import '../domain/audit.dart';
import '../domain/draft.dart';
import '../domain/model.dart';
import 'demo.dart';

/// The member using the app. Sign-in with a phone number takes its place once there is a server.
class Session extends Notifier<String?> {
  @override
  String? build() => null;
  void signIn(String memberId) => state = memberId;
  void signOut() => state = null;
}

final sessionProvider = NotifierProvider<Session, String?>(Session.new);

/// The clock for audit entries, overridable in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

class GroupStore extends Notifier<Group?> {
  @override
  Group? build() => null;

  String get _me => ref.read(sessionProvider) ?? state!.members.first.id;
  DateTime get _now => ref.read(clockProvider)();

  void _log(AuditKind kind, String what, [String detail = '', String? by]) {
    final g = state;
    if (g == null) return;
    state = g.copyWith(
      audit: append(g.audit, at: _now, by: by ?? _me, kind: kind, what: what, detail: detail),
    );
  }

  // ── Approvals ───────────────────────────────────────────────────────────

  /// Does [c] now, or, where the group has put it behind agreement, asks the people who must agree.
  /// Returns true when it was done at once.
  bool _ask(Change c, String title, [String detail = '']) {
    final g = state!;
    final gate = g.gateFor(c);
    if (gate == null && c is! LoanAsk) {
      _apply(c);
      return true;
    }
    final r = Request(id: 'r${g.requests.length + 1}', change: c, title: title, detail: detail, by: _me, at: _now, gate: gate ?? const Gate());
    _set((g) => g.copyWith(requests: [...g.requests, r]));
    if (gate == null) {
      _decide(r.id, Outcome.agreed);
      return true;
    }
    _log(AuditKind.approval, 'Asked: $title', [if (detail.isNotEmpty) detail, _how(state!, r)].join(' · '));
    return false;
  }

  String _how(Group g, Request r) => r.isVote ? 'put to a vote' : 'needs ${r.gate.need} other ${r.gate.who.one(r.gate.need)}';

  /// Puts a question to every member.
  void startVote(String question, [String detail = '']) {
    final g = state!;
    final r = Request(id: 'r${g.requests.length + 1}', change: const Motion(), title: question, detail: detail, by: _me, at: _now, gate: const Gate(vote: true));
    _set((g) => g.copyWith(requests: [...g.requests, r]));
    _log(AuditKind.approval, 'Started a vote: $question', detail);
  }

  void answer(String id, bool yes) {
    final g = state!;
    final r = g.requests.firstWhere((x) => x.id == id);
    if (!g.mayAnswer(_me, r)) return;
    _setRequest(r.copyWith(answers: {...r.answers, _me: yes}));
    _log(AuditKind.approval, r.isVote ? 'Voted ${yes ? 'yes' : 'no'}: ${r.title}' : '${yes ? 'Agreed to' : 'Said no to'}: ${r.title}');
    final now = state!.requests.firstWhere((x) => x.id == id);
    final out = state!.tally(now);
    if (out != Outcome.waiting) _decide(id, out);
  }

  /// The asker takes a request back while it is still waiting.
  void withdraw(String id) {
    final r = state!.requests.firstWhere((x) => x.id == id);
    if (!r.open || r.by != _me) return;
    _setRequest(r.copyWith(outcome: Outcome.withdrawn, decided: _now));
    _log(AuditKind.approval, 'Withdrew: ${r.title}');
  }

  void _decide(String id, Outcome out) {
    final r = state!.requests.firstWhere((x) => x.id == id);
    _setRequest(r.copyWith(outcome: out, decided: _now));
    final g = state!;
    String names(bool a) => [
      for (final e in r.answers.entries)
        if (e.value == a) g.member(e.key).firstName,
    ].join(', ');
    if (r.answers.isEmpty) return;
    final tally = r.isVote
        ? '${r.yes} yes · ${r.no} no'
        : out == Outcome.agreed
        ? 'agreed by ${names(true)}'
        : 'no from ${names(false)}';
    _log(AuditKind.approval, '${out == Outcome.agreed ? (r.isVote ? 'Vote passed' : 'Agreed') : (r.isVote ? 'Vote failed' : 'Turned down')}: ${r.title}', tally);
    if (out == Outcome.agreed) _apply(r.change, by: r.by, note: tally);
  }

  void _setRequest(Request r) => _set((g) => g.copyWith(requests: [for (final x in g.requests) x.id == r.id ? r : x]));

  void _apply(Change c, {String? by, String note = ''}) {
    String plus(String d) => [if (d.isNotEmpty) d, if (note.isNotEmpty) note].join(' · ');
    switch (c) {
      case LevelChange(:final memberId, :final level):
        final m = state!.member(memberId);
        _set((g) => g.copyWith(members: [for (final x in g.members) x.id == memberId ? x.copyWith(level: level) : x]));
        _log(AuditKind.access, '${m.name} is now ${_aLevel(level)}', plus('was ${m.level.label.toLowerCase()}'), by);
      case AccessChange(:final level, :final perm, :final on):
        _set((g) => g.copyWith(access: g.access.with_(level, perm, on)));
        _log(AuditKind.access, '${level.plural} can ${on ? 'now' : 'no longer'} ${perm.phrase}', plus(''), by);
      case RulesChange(:final rules):
        final old = state!.rules;
        _set((g) => g.copyWith(rules: rules));
        final changes = _ruleChanges(old, rules);
        if (changes.isNotEmpty) _log(AuditKind.rules, 'Changed the rules', plus(changes.join(' · ')), by);
      case LookChange(:final name, :final brand):
        final g = state!;
        _set((g) => g.copyWith(name: name, brand: brand));
        if (name != null && name != g.name) _log(AuditKind.group, 'Renamed the group', plus('${g.name} → $name'), by);
        final changes = brand == null ? const <String>[] : _lookChanges(g.brand, brand);
        if (changes.isNotEmpty) _log(AuditKind.group, 'Changed the group\u2019s look', plus(changes.join(' · ')), by);
      case ApprovalsChange(:final approvals):
        final old = state!.approvals;
        _set((g) => g.copyWith(approvals: approvals));
        final changes = [
          for (final a in Act.values)
            if (old.of(a) != approvals.of(a)) '${a.label}: ${_short(old.of(a))} → ${_short(approvals.of(a))}',
        ];
        if (changes.isNotEmpty) _log(AuditKind.approval, 'Changed who must agree', plus(changes.join(' · ')), by);
      case NewMember(:final member):
        _set((g) => g.copyWith(members: [...g.members, member]));
        _log(AuditKind.member, 'Added ${member.name}', plus([?member.phone, if (member.roles.isNotEmpty) member.roles.map((r) => r.label).join(', ')].join(' · ')), by);
      case LoanAsk() || Motion():
        break; // an agreed loan is given at the meeting; a vote's outcome is its own record
    }
  }

  String _short(Gate g) => g.vote
      ? 'a vote'
      : g.need == 0
      ? 'no one else'
      : '${g.need} ${g.who.one(g.need)}${g.above > 0 ? ' over ${money(g.above)}' : ''}';

  bool setApprovals(Approvals a) {
    final old = state!.approvals;
    final changes = [
      for (final x in Act.values)
        if (old.of(x) != a.of(x)) '${x.label}: ${_short(old.of(x))} → ${_short(a.of(x))}',
    ];
    if (changes.isEmpty) return true;
    return _ask(ApprovalsChange(a), 'Change who must agree', changes.join(' · '));
  }

  /// A member asks for a loan between meetings; once agreed it is given at the next meeting.
  bool askLoan(String memberId, int amount, Term term) {
    final g = state!, m = g.member(memberId), charge = chargeFor(amount, g.rules.chargeBp, term);
    return _ask(LoanAsk(memberId, amount, term), 'Lend ${m.name} ${money(amount)}', '${term.label} · pays back ${money(amount + charge)}');
  }

  void _set(Group Function(Group) f) {
    final g = state;
    if (g != null) state = f(g);
  }

  void openDemo() {
    state = demoGroup();
    ref.read(sessionProvider.notifier).signIn('m0');
  }

  void create(Group g) {
    final first = g.members.first.copyWith(level: Level.admin);
    state = g.copyWith(members: [first, ...g.members.skip(1)]);
    ref.read(sessionProvider.notifier).signIn(first.id);
    _log(AuditKind.group, 'Set up ${g.name}', '${plural(g.members.length, 'member')} · a share costs ${money(g.rules.shareValue)}');
  }

  void leave() {
    ref.read(sessionProvider.notifier).signOut();
    state = null;
  }

  void closeMeeting(Draft d) {
    _set(d.closeInto);
    final g = state!, m = g.meetings.last, v = g.rules.shareValue;
    for (final (i, n) in d.loans.indexed) {
      final rid = n.requestId;
      if (rid != null) _setRequest(state!.requests.firstWhere((r) => r.id == rid).copyWith(loanId: m.loansGiven[i]));
    }
    final repaid = m.repayments.values.fold(0, (s, x) => s + x);
    final fines = m.fines.fold(0, (s, f) => s + f.amount);
    final here = m.attendance.values.where((a) => a == Attend.present || a == Attend.late).length;
    _log(
      AuditKind.meeting,
      'Held meeting ${m.number}',
      [
        '$here here',
        'shares ${money(m.sharesBought * v)}',
        if (repaid > 0) 'repaid ${money(repaid)}',
        if (fines > 0) 'fines ${money(fines)}',
        if (m.counted != null) 'counted ${money(m.counted!)}',
      ].join(' · '),
    );
    for (final id in m.loansGiven) {
      final l = g.loan(id);
      _log(AuditKind.loan, 'Lent ${g.member(l.memberId).name} ${money(l.amount)}', '${l.term.label} · pays back ${money(l.total)} by ${day(l.due)}');
    }
    for (final x in m.grants) {
      _log(AuditKind.meeting, 'Paid ${g.member(x.memberId).name} ${money(x.amount)} from the social fund', x.reason);
    }
  }

  /// Saves a member's details. Adding someone may need others to agree; returns false when it was sent for that.
  bool saveMember(Member m) {
    final g = state!;
    final i = g.members.indexWhere((x) => x.id == m.id);
    final old = i < 0 ? null : g.members[i];
    if (old == null) return _ask(NewMember(m), 'Add ${m.name}', [?m.phone, if (m.roles.isNotEmpty) m.roles.map((r) => r.label).join(', ')].join(' · '));
    _set((g) {
      final list = [...g.members];
      i < 0 ? list.add(m) : list[i] = m;
      return g.copyWith(members: list);
    });
    final a = old.identity, b = m.identity;
    final changes = [
      if (old.name != m.name) 'name ${old.name} → ${m.name}',
      if (old.phone != m.phone) 'phone ${old.phone ?? 'none'} → ${m.phone ?? 'none'}',
      if (old.roles.length != m.roles.length || !old.roles.containsAll(m.roles)) 'role ${_roles(old)} → ${_roles(m)}',
      if (a.nin != b.nin) a.nin == null ? 'ID number added' : 'ID number changed',
      if (a.photo != b.photo) a.photo == null ? 'photo added' : 'photo changed',
      if (a.idFront != b.idFront || a.idBack != b.idBack) 'ID card photographed',
      if (a.born != b.born || a.lives != b.lives) 'personal details changed',
      if (a.kin != b.kin || a.kinPhone != b.kinPhone) 'next of kin changed',
    ];
    if (changes.isNotEmpty) _log(AuditKind.member, 'Changed ${m.name}\u2019s details', changes.join(' · '));
    return true;
  }

  /// An officer has compared the ID card with the person.
  void checkIdentity(String memberId) {
    final m = state!.member(memberId);
    _set(
      (g) => g.copyWith(
        members: [
          for (final x in g.members)
            x.id == memberId
                ? x.copyWith(
                    identity: x.identity.copyWith(checkedBy: _me, checkedOn: _now),
                  )
                : x,
        ],
      ),
    );
    final nin = m.identity.nin!;
    _log(AuditKind.member, 'Checked ${m.name}\u2019s ID card', 'ID ending ${nin.substring(nin.length - 4)}');
  }

  bool setLevel(String memberId, Level level) {
    final m = state!.member(memberId);
    if (m.level == level) return true;
    return _ask(LevelChange(memberId, level), 'Make ${m.name} ${_aLevel(level)}', 'now ${_aLevel(m.level)}');
  }

  bool setAccess(Level level, Perm p, bool on) => _ask(AccessChange(level, p, on), '${level.plural} can ${on ? '' : 'no longer '}${p.phrase}');

  bool setRules(Rules r) {
    final changes = _ruleChanges(state!.rules, r);
    if (changes.isEmpty) return true;
    return _ask(RulesChange(r), 'Change the rules', changes.join(' · '));
  }

  bool setLook({String? name, Brand? brand}) {
    final g = state!;
    final changes = [if (name != null && name != g.name) 'name ${g.name} → $name', if (brand != null) ..._lookChanges(g.brand, brand)];
    if (changes.isEmpty) return true;
    return _ask(LookChange(name: name, brand: brand), 'Change the group\u2019s name or look', changes.join(' · '));
  }
}

String _aLevel(Level l) => switch (l) {
  Level.admin => 'an admin',
  Level.officer => 'an officer',
  Level.member => 'a member',
};

List<String> _lookChanges(Brand a, Brand b) => [if (b.colour != a.colour) 'colour', if (b.shortName != a.shortName) 'name under the icon', if (b.logo != a.logo) 'logo'];

String _roles(Member m) => m.roles.isEmpty ? 'member' : m.roles.map((r) => r.label.toLowerCase()).join(', ');

List<String> _ruleChanges(Rules a, Rules b) => [
  if (a.shareValue != b.shareValue) 'a share ${money(a.shareValue)} → ${money(b.shareValue)}',
  if (a.maxShares != b.maxShares) 'most shares ${a.maxShares} → ${b.maxShares}',
  if (a.socialFund != b.socialFund) 'social fund ${money(a.socialFund)} → ${money(b.socialFund)}',
  if (a.chargeBp != b.chargeBp) 'service charge ${pct(a.chargeBp)} → ${pct(b.chargeBp)} a month',
  if (a.loanTimes != b.loanTimes) 'borrow up to ${a.loanTimes}× → ${b.loanTimes}× savings',
  if (a.maxTerm != b.maxTerm) 'longest loan ${a.maxTerm?.label ?? 'no limit'} → ${b.maxTerm?.label ?? 'no limit'}',
  if (a.loanEvery != b.loanEvery) 'loans every ${a.loanEvery} → ${b.loanEvery} meetings',
  if (a.lateFine != b.lateFine) 'late fine ${money(a.lateFine)} → ${money(b.lateFine)}',
  if (a.absentFine != b.absentFine) 'absence fine ${money(a.absentFine)} → ${money(b.absentFine)}',
  if (a.weekday != b.weekday) 'meets ${weekdayName(a.weekday)} → ${weekdayName(b.weekday)}',
  ..._fineChanges(a.fines.where((f) => f.isOther), b.fines.where((f) => f.isOther)),
];

List<String> _fineChanges(Iterable<FineType> a, Iterable<FineType> b) {
  final before = {for (final f in a) f.name.toLowerCase(): f}, after = {for (final f in b) f.name.toLowerCase(): f};
  return [
    for (final f in b)
      if (before[f.name.toLowerCase()] case final old?)
        if (old.amount != f.amount) '${f.name.toLowerCase()} fine ${money(old.amount)} → ${money(f.amount)}' else if (old.name != f.name) 'fine ${old.name} renamed ${f.name}' else ...[]
      else
        'new fine: ${f.name}, ${money(f.amount)}',
    for (final f in a)
      if (!after.containsKey(f.name.toLowerCase())) 'no more fine for ${f.name.toLowerCase()}',
  ];
}

final groupProvider = NotifierProvider<GroupStore, Group?>(GroupStore.new);

/// The signed-in member, if any.
final meProvider = Provider<Member?>((ref) {
  final g = ref.watch(groupProvider), id = ref.watch(sessionProvider);
  if (g == null || id == null) return null;
  for (final m in g.members) {
    if (m.id == id) return m;
  }
  return null;
});

/// What the signed-in member may do. Everyone may see their own savings and loans.
final canProvider = Provider.family<bool, Perm>((ref, p) {
  final g = ref.watch(groupProvider), me = ref.watch(meProvider);
  return g != null && me != null && g.can(me.id, p);
});

final isAdminProvider = Provider<bool>((ref) => ref.watch(meProvider)?.level == Level.admin);

/// The meeting in progress, if any. It survives leaving the meeting screens, so a meeting can be continued.
class MeetingStore extends Notifier<Draft?> {
  @override
  Draft? build() => null;

  Draft start(Group g) => state ??= Draft.next(g);
  void set(Draft d) => state = d;
  void edit(Draft Function(Draft) f) {
    final d = state;
    if (d != null) state = f(d);
  }

  void discard() => state = null;

  void close() {
    final d = state;
    if (d == null) return;
    ref.read(groupProvider.notifier).closeMeeting(d);
    state = null;
  }
}

final meetingProvider = NotifierProvider<MeetingStore, Draft?>(MeetingStore.new);

/// Today, overridable in tests and screenshots.
final todayProvider = Provider<DateTime>((ref) {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
});
