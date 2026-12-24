/// A practice group, so the app can be tried before a real group is set up. Deterministic, so screenshots match.
library;

import 'dart:math';

import '../core/format.dart';
import '../core/money.dart';
import '../domain/access.dart';
import '../domain/approval.dart';
import '../domain/audit.dart';
import '../domain/model.dart';

const ugx = Currency('UGX', 'UGX\u00a0', 0);

String _phone(int i) {
  const prefixes = ['77', '78', '70', '75', '74', '76'];
  final n = (i * 7919 + 1301) * 104729 % 10000000;
  return '07${prefixes[i % prefixes.length][1]}${n.toString().padLeft(7, '0')}';
}

Group demoGroup() {
  const names = [
    'Nakato Sarah',
    'Achieng Grace',
    'Namubiru Esther',
    'Akello Florence',
    'Nabirye Harriet',
    'Kisakye Ruth',
    'Auma Christine',
    'Nansubuga Agnes',
    'Atim Margaret',
    'Namatovu Juliet',
    'Babirye Rose',
    'Apio Betty',
    'Nalwoga Joyce',
    'Ssekandi Mary',
    'Adong Lillian',
    'Nakimuli Brenda',
    'Kyomugisha Annet',
    'Tumusiime Prossy',
    'Amongin Dorcas',
    'Namaganda Sylvia',
  ];
  final roles = <int, Set<Role>>{
    0: {Role.chair},
    1: {Role.secretary},
    2: {Role.treasurer},
    3: {Role.counter},
    4: {Role.counter},
    6: {Role.keyHolder},
    9: {Role.keyHolder},
    13: {Role.keyHolder},
  };
  final members = [for (var i = 0; i < names.length; i++) Member(id: 'm$i', name: names[i], phone: _phone(i), roles: roles[i] ?? const {}, identity: _identity(i))];

  const rules = Rules(
    currency: ugx,
    shareValue: 2000,
    socialFund: 1000,
    chargeBp: 1000,
    loanTimes: 3,
    maxTerm: Term(12),
    weekday: DateTime.saturday,
    cycleWeeks: 40,
    lateFine: 1000,
    absentFine: 2000,
    fines: [FineType('Lateness', 1000), FineType('Absence', 2000), FineType('Phone ringing', 500), FineType('Lost passbook', 5000)],
  );

  final start = DateTime(2026, 9, 12);
  final rnd = Random(7);
  var group = Group(
    id: 'demo',
    name: 'Tusubira Women\'s Group',
    rules: rules,
    cycle: Cycle(number: 2, start: start),
    members: members,
    openingSocial: 64000,
  );

  final loans = <Loan>[];
  final meetings = <Meeting>[];
  for (var n = 1; n <= 15; n++) {
    final date = start.add(Duration(days: 7 * (n - 1)));
    final loanMeeting = n % 4 == 0;
    final attendance = <String, Attend>{};
    final social = <String, int>{};
    final shares = <String, int>{};
    final fines = <Fine>[];
    for (final m in members) {
      final r = rnd.nextInt(100);
      final a = r < 84
          ? Attend.present
          : r < 92
          ? Attend.late
          : r < 95
          ? Attend.sent
          : Attend.absent;
      attendance[m.id] = a;
      if (a == Attend.absent) {
        fines.add(Fine(m.id, 'Absence', rules.absentFine));
        continue;
      }
      if (a == Attend.late) fines.add(Fine(m.id, 'Lateness', rules.lateFine));
      social[m.id] = rules.socialFund;
      shares[m.id] = [1, 2, 2, 3, 3, 3, 4, 5, 5, 5][rnd.nextInt(10)];
    }
    // Repayments on open loans: steady instalments, one borrower falls behind.
    final repayments = <String, int>{};
    for (final l in List.of(loans)) {
      if (l.repaid) continue;
      if (l.memberId == 'm11' && n > 9) continue; // Apio stopped paying
      final instalment = (l.total / (l.due.difference(l.issued).inDays / 7)).ceil();
      final pay = instalment > l.balance ? l.balance : ((instalment + 999) ~/ 1000) * 1000;
      final amount = pay > l.balance ? l.balance : pay;
      repayments[l.id] = amount;
      loans[loans.indexOf(l)] = l.withPayment(Payment(n, date, amount));
    }
    final given = <String>[];
    if (loanMeeting) {
      final borrowers = switch (n) {
        4 => ['m2', 'm7', 'm11'],
        8 => ['m0', 'm5', 'm14'],
        12 => ['m3', 'm9', 'm16', 'm18'],
        _ => <String>[],
      };
      for (final b in borrowers) {
        final id = 'l${loans.length + 1}';
        // Within the rule: up to three times what the borrower has saved, in round tens of thousands.
        final saved = (meetings.fold(0, (s, m) => s + (m.shares[b] ?? 0)) + (shares[b] ?? 0)) * rules.shareValue;
        final wanted = [150000, 200000, 120000, 250000, 180000][loans.length % 5];
        final cap = saved * rules.loanTimes ~/ 10000 * 10000;
        final amount = wanted < cap ? wanted : cap;
        final term = b == 'm11'
            ? const Term(8)
            : b == 'm16'
            ? const Term(3, TermUnit.months)
            : const Term(12); // Apio's short loan is the one that falls overdue
        loans.add(Loan(id: id, memberId: b, amount: amount, chargeBp: rules.chargeBp, term: term, issued: date, meeting: n));
        given.add(id);
      }
    }
    final grants = n == 6
        ? [const Grant('m8', 'Funeral', 50000)]
        : n == 13
        ? [const Grant('m15', 'Hospital', 40000)]
        : <Grant>[];
    meetings.add(
      Meeting(
        number: n,
        date: date,
        loanMeeting: loanMeeting,
        attendance: attendance,
        social: social,
        grants: grants,
        shares: shares,
        repayments: repayments,
        fines: fines,
        loansGiven: given,
        keys: const ['m6', 'm9', 'm13'],
      ),
    );
    group = group.copyWith(meetings: List.of(meetings), loans: List.of(loans));
  }
  // Two admins, so no one of them changes the group alone.
  group = group.copyWith(
    members: [for (final m in group.members) m.id == 'm1' ? m.copyWith(level: Level.admin) : m],
    approvals: Approvals.standard,
  );
  group = group.copyWith(requests: _requests(group));
  return group.copyWith(audit: _history(group));
}

/// Requests and votes in the practice group: some waiting, some decided.
List<Request> _requests(Group g) {
  const officers = Gate(need: 1, who: Who.officers);
  const admins = Gate(need: 1, who: Who.admins);
  const loans = Gate(need: 2, who: Who.officers, above: 300000);
  const vote = Gate(vote: true);
  final margaret = g.member('m8'), agnes = g.member('m7');
  return [
    Request(
      id: 'r1',
      change: RulesChange(g.rules),
      title: 'Change the rules',
      detail: 'late fine ${money(500)} → ${money(1000)}',
      by: 'm0',
      at: DateTime(2026, 11, 28, 12, 20),
      gate: admins,
      answers: const {'m1': true},
      outcome: Outcome.agreed,
      decided: DateTime(2026, 11, 28, 18, 2),
    ),
    Request(
      id: 'r2',
      change: const LoanAsk('m11', 900000, Term(6, TermUnit.months)),
      title: 'Lend Apio Betty ${money(900000)}',
      detail: '6 months · pays back ${money(1440000)}',
      by: 'm11',
      at: DateTime(2026, 12, 9, 19, 40),
      gate: loans,
      answers: const {'m2': false, 'm1': false, 'm3': false, 'm4': false},
      outcome: Outcome.refused,
      decided: DateTime(2026, 12, 11, 8, 15),
    ),
    Request(
      id: 'r3',
      change: const Motion(),
      title: 'Buy a tent and 50 chairs to hire out',
      detail: 'About ${money(2400000)} from the social fund; hire income goes back into it',
      by: 'm0',
      at: DateTime(2026, 12, 19, 12, 5),
      gate: vote,
      answers: const {'m0': true, 'm1': true, 'm2': true, 'm4': true, 'm6': false, 'm7': true, 'm9': true, 'm10': false, 'm12': true, 'm14': false, 'm15': true},
    ),
    Request(
      id: 'r4',
      change: const LoanAsk('m8', 320000, Term(3, TermUnit.months)),
      title: 'Lend ${margaret.name} ${money(320000)}',
      detail: '3 months · pays back ${money(416000)}',
      by: 'm8',
      at: DateTime(2026, 12, 22, 20, 14),
      gate: loans,
      answers: const {'m2': true},
    ),
    Request(id: 'r5', change: const LevelChange('m7', Level.officer), title: 'Make ${agnes.name} an officer', detail: 'now a member', by: 'm1', at: DateTime(2026, 12, 23, 9, 31), gate: admins),
    Request(
      id: 'r6',
      change: NewMember(Member(id: 'm20', name: 'Nyakato Doreen', phone: _phone(20))),
      title: 'Add Nyakato Doreen',
      detail: phone(_phone(20)),
      by: 'm2',
      at: DateTime(2026, 12, 23, 17, 48),
      gate: officers,
    ),
  ];
}

const _places = ['Kireka', 'Namugongo', 'Kyaliwajjala', 'Bweyogerere', 'Seeta', 'Kira', 'Mbalwa', 'Nsasa'];
const _kin = ['Okello James', 'Mukasa Peter', 'Wasswa John', 'Nankya Irene', 'Opio David', 'Kato Moses', 'Akena Paul', 'Nabukenya Ann'];

/// ID details for the practice members: most checked, one waiting for an officer to check, two not yet given.
Identity _identity(int i) {
  if (i >= 18) return i == 18 ? const Identity(lives: 'Kira') : const Identity();
  final r = Random(100 + i);
  final yy = 70 + r.nextInt(28);
  final digits = List.generate(8, (_) => r.nextInt(10)).join();
  final letters = String.fromCharCodes([65 + r.nextInt(26), 65 + r.nextInt(26)]);
  final checked = i != 17;
  return Identity(
    nin: 'CF$yy$digits$letters',
    born: DateTime(1900 + yy, 1 + r.nextInt(12), 1 + r.nextInt(28)),
    lives: _places[i % _places.length],
    kin: _kin[i % _kin.length],
    kinPhone: _phone(40 + i),
    photo: 'demo:photo:m$i',
    idFront: 'demo:id-front:m$i',
    idBack: 'demo:id-back:m$i',
    checkedBy: checked ? 'm1' : null,
    checkedOn: checked ? DateTime(2026, 9, 12 + (i % 3) * 7, 12, 10 + i) : null,
  );
}

/// What the audit trail would hold after the practice group's first fifteen meetings.
List<AuditEntry> _history(Group g) {
  final v = g.rules.shareValue;
  final items = <(DateTime, String, AuditKind, String, String)>[
    (DateTime(2026, 9, 5, 10, 12), 'm0', AuditKind.group, 'Set up ${g.name}', 'Cycle 2 · a share costs ${money(v)}'),
    (DateTime(2026, 9, 5, 10, 26), 'm0', AuditKind.member, 'Added ${g.members.length} members', '${g.members[0].name}, ${g.members[1].name} and ${g.members.length - 2} others'),
    (DateTime(2026, 9, 5, 10, 31), 'm0', AuditKind.access, 'Officers can now see the audit trail', ''),
    (DateTime(2026, 10, 24, 12, 4), 'm0', AuditKind.rules, 'Changed the rules', 'fine for a ringing phone ${money(1000)} → ${money(500)}'),
    (DateTime(2026, 11, 7, 12, 18), 'm2', AuditKind.member, 'Changed Achieng Grace\u2019s details', 'phone changed'),
    (DateTime(2026, 11, 21, 12, 40), 'm0', AuditKind.access, 'Members can now see meeting records', ''),
    (DateTime(2026, 11, 28, 12, 10), 'm0', AuditKind.access, 'Achieng Grace is now an admin', 'was officer'),
    (DateTime(2026, 11, 28, 12, 14), 'm0', AuditKind.approval, 'Changed who must agree', 'admin changes, rules, new members and loans over ${money(300000)} now need others to agree'),
    for (final r in g.requests) ...[
      (r.at, r.by, AuditKind.approval, r.isVote ? 'Started a vote: ${r.title}' : 'Asked: ${r.title}', r.detail),
      for (final (k, e) in r.answers.entries.indexed)
        (r.at.add(Duration(minutes: 30 + 47 * k)), e.key, AuditKind.approval, r.isVote ? 'Voted ${e.value ? 'yes' : 'no'}: ${r.title}' : '${e.value ? 'Agreed to' : 'Said no to'}: ${r.title}', ''),
      if (r.decided != null)
        (
          r.decided!,
          r.by,
          AuditKind.approval,
          '${r.outcome == Outcome.agreed ? 'Agreed' : 'Turned down'}: ${r.title}',
          r.outcome == Outcome.agreed
              ? 'agreed by ${[for (final e in r.answers.entries)
                  if (e.value) g.member(e.key).firstName].join(', ')}'
              : '${r.no} said no',
        ),
      if (r.outcome == Outcome.agreed && r.change is RulesChange) (r.decided!.add(const Duration(seconds: 1)), r.by, AuditKind.rules, 'Changed the rules', '${r.detail} · agreed by Grace'),
    ],
    for (final m in g.members)
      if (m.identity.checkedOn != null) (m.identity.checkedOn!, m.identity.checkedBy!, AuditKind.member, 'Checked ${m.name}\u2019s ID card', 'ID ending ${m.identity.nin!.substring(10)}'),
  ];
  for (final m in g.meetings) {
    final at = DateTime(m.date.year, m.date.month, m.date.day, 11, 35 + m.number % 20);
    final repaid = m.repayments.values.fold(0, (s, x) => s + x);
    final fines = m.fines.fold(0, (s, f) => s + f.amount);
    final here = m.attendance.values.where((a) => a == Attend.present || a == Attend.late).length;
    items.add((
      at,
      'm1',
      AuditKind.meeting,
      'Held meeting ${m.number}',
      ['$here here', 'shares ${money(m.sharesBought * v)}', if (repaid > 0) 'repaid ${money(repaid)}', if (fines > 0) 'fines ${money(fines)}'].join(' · '),
    ));
    for (final (k, id) in m.loansGiven.indexed) {
      final l = g.loan(id);
      items.add((at.add(Duration(minutes: 1 + k)), 'm1', AuditKind.loan, 'Lent ${g.member(l.memberId).name} ${money(l.amount)}', '${l.term.label} · pays back ${money(l.total)} by ${day(l.due)}'));
    }
    for (final x in m.grants) {
      items.add((at.add(const Duration(minutes: 5)), 'm2', AuditKind.meeting, 'Paid ${g.member(x.memberId).name} ${money(x.amount)} from the social fund', x.reason));
    }
  }
  items.sort((a, b) => a.$1.compareTo(b.$1));
  var trail = <AuditEntry>[];
  for (final (at, by, kind, what, detail) in items) {
    trail = append(trail, at: at, by: by, kind: kind, what: what, detail: detail);
  }
  return trail;
}
