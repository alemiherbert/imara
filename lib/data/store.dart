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

  void _log(AuditKind kind, String what, [String detail = '']) {
    final g = state;
    if (g == null) return;
    state = g.copyWith(
      audit: append(g.audit, at: _now, by: _me, kind: kind, what: what, detail: detail),
    );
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

  void saveMember(Member m) {
    final g = state!;
    final i = g.members.indexWhere((x) => x.id == m.id);
    final old = i < 0 ? null : g.members[i];
    _set((g) {
      final list = [...g.members];
      i < 0 ? list.add(m) : list[i] = m;
      return g.copyWith(members: list);
    });
    if (old == null) {
      _log(AuditKind.member, 'Added ${m.name}', [?m.phone, if (m.roles.isNotEmpty) m.roles.map((r) => r.label).join(', ')].join(' · '));
      return;
    }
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

  void setLevel(String memberId, Level level) {
    final m = state!.member(memberId);
    if (m.level == level) return;
    _set((g) => g.copyWith(members: [for (final x in g.members) x.id == memberId ? x.copyWith(level: level) : x]));
    _log(
      AuditKind.access,
      '${m.name} is now ${level == Level.admin
          ? 'an admin'
          : level == Level.officer
          ? 'an officer'
          : 'a member'}',
      'was ${m.level.label.toLowerCase()}',
    );
  }

  void setAccess(Level level, Perm p, bool on) {
    _set((g) => g.copyWith(access: g.access.with_(level, p, on)));
    _log(AuditKind.access, '${level.plural} can ${on ? 'now' : 'no longer'} ${p.phrase}');
  }

  void setRules(Rules r) {
    final old = state!.rules;
    _set((g) => g.copyWith(rules: r));
    final changes = _ruleChanges(old, r);
    if (changes.isNotEmpty) _log(AuditKind.rules, 'Changed the rules', changes.join(' · '));
  }

  void setLook({String? name, Brand? brand}) {
    final g = state!;
    _set((g) => g.copyWith(name: name, brand: brand));
    if (name != null && name != g.name) _log(AuditKind.group, 'Renamed the group', '${g.name} → $name');
    if (brand != null) {
      final b = g.brand;
      final changes = [if (brand.colour != b.colour) 'colour', if (brand.shortName != b.shortName) 'name under the icon', if (brand.logo != b.logo) 'logo'];
      if (changes.isNotEmpty) _log(AuditKind.group, 'Changed the group\u2019s look', changes.join(' · '));
    }
  }
}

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
];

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
