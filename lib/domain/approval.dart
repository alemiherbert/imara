/// Steps that need other people to agree, and votes.
///
/// The group's admins choose, for each kind of step, how many other people must agree and who they
/// may be: other admins, officers, or any member, or a vote of everyone. Nobody can agree to their
/// own request, and a change to these settings goes through them too, so no one person can loosen
/// them alone. Every request and every answer is written to the audit trail.
library;

import 'access.dart';
import 'model.dart';

/// The kinds of step a group can put behind agreement.
enum Act { access, rules, members, loans }

extension ActName on Act {
  String get label => switch (this) {
    Act.access => 'Admins and who can see what',
    Act.rules => 'Rules, the group\u2019s look and these approvals',
    Act.members => 'Adding members',
    Act.loans => 'Loans',
  };
}

/// Who may agree to a request.
enum Who { admins, officers, everyone }

extension WhoName on Who {
  String one(int n) => switch (this) {
    Who.admins => n == 1 ? 'admin' : 'admins',
    Who.officers => n == 1 ? 'officer or admin' : 'officers or admins',
    Who.everyone => n == 1 ? 'member' : 'members',
  };
  String get label => switch (this) {
    Who.admins => 'Admins',
    Who.officers => 'Officers and admins',
    Who.everyone => 'Any member',
  };
  bool includes(Level l) => switch (this) {
    Who.admins => l == Level.admin,
    Who.officers => l != Level.member,
    Who.everyone => true,
  };
}

/// How one kind of step is decided.
class Gate {
  const Gate({this.need = 0, this.who = Who.officers, this.vote = false, this.above = 0});

  /// How many other people must agree; 0 means the person doing it decides alone.
  final int need;
  final Who who;

  /// Decided by a vote of all members instead: more than half must say yes.
  final bool vote;

  /// For loans: only amounts above this need agreement. 0 means every loan.
  final int above;

  bool get alone => !vote && need == 0;

  bool covers(int amount) => !alone && amount > above;

  Gate copyWith({int? need, Who? who, bool? vote, int? above}) => Gate(need: need ?? this.need, who: who ?? this.who, vote: vote ?? this.vote, above: above ?? this.above);

  @override
  bool operator ==(Object other) => other is Gate && other.need == need && other.who == who && other.vote == vote && other.above == above;
  @override
  int get hashCode => Object.hash(need, who, vote, above);
}

class Approvals {
  const Approvals([this.gates = const {}]);
  final Map<Act, Gate> gates;

  /// What a new group starts with: one person can act alone until there are others to share the load.
  static const open = Approvals();

  /// A sensible setup once a group has two admins.
  static const standard = Approvals({
    Act.access: Gate(need: 1, who: Who.admins),
    Act.rules: Gate(need: 1, who: Who.admins),
    Act.members: Gate(need: 1, who: Who.officers),
    Act.loans: Gate(need: 2, who: Who.officers, above: 300000),
  });

  Gate of(Act a) => gates[a] ?? const Gate();
  Approvals with_(Act a, Gate g) => Approvals({...gates, a: g});
}

/// What a request would do once agreed.
sealed class Change {
  const Change();
}

class LevelChange extends Change {
  const LevelChange(this.memberId, this.level);
  final String memberId;
  final Level level;
}

class AccessChange extends Change {
  const AccessChange(this.level, this.perm, this.on);
  final Level level;
  final Perm perm;
  final bool on;
}

class RulesChange extends Change {
  const RulesChange(this.rules);
  final Rules rules;
}

class LookChange extends Change {
  const LookChange({this.name, this.brand});
  final String? name;
  final Brand? brand;
}

class ApprovalsChange extends Change {
  const ApprovalsChange(this.approvals);
  final Approvals approvals;
}

class NewMember extends Change {
  const NewMember(this.member);
  final Member member;
}

/// A loan asked for between meetings, or in one; once agreed it is given at the meeting.
class LoanAsk extends Change {
  const LoanAsk(this.memberId, this.amount, this.term);
  final String memberId;
  final int amount;
  final Term term;
}

/// A question put to all members. Changes nothing by itself; the outcome is the record.
class Motion extends Change {
  const Motion();
}

extension ChangeAct on Change {
  Act? get act => switch (this) {
    LevelChange() || AccessChange() => Act.access,
    RulesChange() || LookChange() || ApprovalsChange() => Act.rules,
    NewMember() => Act.members,
    LoanAsk() => Act.loans,
    Motion() => null,
  };

  /// The member the change is about, who can't agree to it.
  String? get about => switch (this) {
    LevelChange(:final memberId) || LoanAsk(:final memberId) => memberId,
    _ => null,
  };
}

enum Outcome { waiting, agreed, refused, withdrawn }

class Request {
  const Request({
    required this.id,
    required this.change,
    required this.title,
    this.detail = '',
    required this.by,
    required this.at,
    required this.gate,
    this.answers = const {},
    this.outcome = Outcome.waiting,
    this.decided,
    this.loanId,
  });

  final String id;
  final Change change;
  final String title, detail;

  /// Who asked.
  final String by;
  final DateTime at;

  /// The setting in force when it was asked; later changes don't move the goalposts.
  final Gate gate;

  /// Member id → agreed (true) or said no (false).
  final Map<String, bool> answers;
  final Outcome outcome;
  final DateTime? decided;

  /// For an agreed loan: the loan it became, once given at a meeting.
  final String? loanId;

  bool get isVote => gate.vote || change is Motion;
  bool get open => outcome == Outcome.waiting;
  int get yes => answers.values.where((a) => a).length;
  int get no => answers.values.where((a) => !a).length;

  Request copyWith({Map<String, bool>? answers, Outcome? outcome, DateTime? decided, String? loanId}) => Request(
    id: id,
    change: change,
    title: title,
    detail: detail,
    by: by,
    at: at,
    gate: gate,
    answers: answers ?? this.answers,
    outcome: outcome ?? this.outcome,
    decided: decided ?? this.decided,
    loanId: loanId ?? this.loanId,
  );
}

extension Deciding on Group {
  /// Who may answer: everyone in a vote; otherwise the gate's people, never the asker or the person it's about.
  List<Member> answerers(Request r) => [
    for (final m in members)
      if (r.isVote || (r.gate.who.includes(m.level) && m.id != r.by && m.id != r.change.about)) m,
  ];

  /// Yes answers needed: more than half of all members in a vote.
  int needed(Request r) => r.isVote ? members.length ~/ 2 + 1 : r.gate.need;

  /// How many people could agree to [g] if [by] asked: the most a setting can sensibly require.
  int couldAgree(Gate g, {String? by}) => members.where((m) => g.who.includes(m.level) && m.id != by).length;

  /// What the answers so far add up to.
  Outcome tally(Request r) {
    if (!r.open) return r.outcome;
    final need = needed(r), can = answerers(r).length;
    if (r.yes >= need) return Outcome.agreed;
    if (r.yes + (can - r.answers.length) < need) return Outcome.refused;
    return Outcome.waiting;
  }

  bool mayAnswer(String memberId, Request r) => r.open && !r.answers.containsKey(memberId) && answerers(r).any((m) => m.id == memberId);

  List<Request> waitingFor(String memberId) => [
    for (final r in requests.reversed)
      if (mayAnswer(memberId, r)) r,
  ];

  /// Agreed loans not yet handed out.
  List<Request> loansToGive() => [
    for (final r in requests)
      if (r.outcome == Outcome.agreed && r.change is LoanAsk && r.loanId == null) r,
  ];

  /// The gate that applies to [c], or null when the person can act alone.
  Gate? gateFor(Change c) {
    final a = c.act;
    if (a == null) return null;
    final g = approvals.of(a);
    if (c is LoanAsk) return g.covers(c.amount) ? g : null;
    return g.alone ? null : g;
  }
}

/// "1 other admin", "2 officers or admins, for loans over 300,000", "A vote of all members".
String gateSummary(Gate g, {String Function(int)? money}) {
  if (g.vote) return 'A vote: more than half of all members';
  if (g.need == 0) return 'No one else needs to agree';
  final base = '${g.need} other ${g.who.one(g.need)} must agree';
  return g.above > 0 && money != null ? '$base, over ${money(g.above)}' : base;
}
