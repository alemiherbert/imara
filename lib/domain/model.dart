/// A savings group (VSLA) and its cycle: members, rules, meetings and loans.
/// Plain immutable data; the arithmetic lives in ledger.dart.
library;

import '../core/money.dart';
import 'access.dart';
import 'approval.dart';
import 'audit.dart';

enum Role { chair, secretary, treasurer, counter, keyHolder }

extension RoleName on Role {
  String get label => switch (this) {
    Role.chair => 'Chair',
    Role.secretary => 'Secretary',
    Role.treasurer => 'Treasurer',
    Role.counter => 'Money counter',
    Role.keyHolder => 'Key holder',
  };
}

class Member {
  const Member({required this.id, required this.name, this.phone, this.roles = const {}, Level? level, this.identity = const Identity()}) : _level = level; // ignore: prefer_initializing_formals
  final String id, name;
  final String? phone;
  final Set<Role> roles;

  /// Know-your-customer details: photo, national ID, next of kin.
  final Identity identity;
  final Level? _level;

  /// What this member may see and do; set by an admin, or from their office.
  Level get level => _level ?? defaultLevel(this);

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return '?';
    return (parts.first[0] + (parts.length > 1 ? parts.last[0] : '')).toUpperCase();
  }

  String get firstName => name.trim().split(RegExp(r'\s+')).first;

  /// The officer title shown under a name; key holders are listed apart.
  String? get title {
    for (final r in [Role.chair, Role.secretary, Role.treasurer, Role.counter]) {
      if (roles.contains(r)) return r.label;
    }
    return null;
  }

  Member copyWith({String? name, String? phone, Set<Role>? roles, Level? level, Identity? identity}) =>
      Member(id: id, name: name ?? this.name, phone: phone ?? this.phone, roles: roles ?? this.roles, level: level ?? _level, identity: identity ?? this.identity);
}

class FineType {
  const FineType(this.name, this.amount);
  final String name;
  final int amount;

  /// Lateness and absence have their own lines in the rules; these are the rest.
  bool get isOther => name != 'Lateness' && name != 'Absence';

  @override
  bool operator ==(Object other) => other is FineType && other.name == name && other.amount == amount;
  @override
  int get hashCode => Object.hash(name, amount);
}

/// The group's constitution: what a share costs, how loans work, when it meets.
class Rules {
  const Rules({
    required this.currency,
    required this.shareValue,
    this.maxShares = 5,
    required this.socialFund,
    this.chargeBp = 1000,
    this.loanTimes = 3,
    this.maxTerm = const Term(12),
    this.everyWeeks = 1,
    this.weekday = DateTime.thursday,
    this.loanEvery = 4,
    this.cycleWeeks = 40,
    this.lateFine = 1000,
    this.absentFine = 2000,
    this.fines = const [],
  });

  final Currency currency;
  final int shareValue, maxShares, socialFund;

  /// Service charge per month (4 weeks), flat on the amount borrowed, in basis points: 1000 = 10%.
  final int chargeBp;

  /// A loan may be up to this many times the member's savings.
  final int loanTimes;

  /// The longest a loan may run; null when the group sets no limit.
  final Term? maxTerm;
  final int everyWeeks, weekday, loanEvery, cycleWeeks;
  final int lateFine, absentFine;

  /// Other fines in the constitution (misconduct, lost passbook…).
  final List<FineType> fines;

  Rules copyWith({
    Currency? currency,
    int? shareValue,
    int? maxShares,
    int? socialFund,
    int? chargeBp,
    int? loanTimes,
    Term? Function()? maxTerm,
    int? everyWeeks,
    int? weekday,
    int? loanEvery,
    int? cycleWeeks,
    int? lateFine,
    int? absentFine,
    List<FineType>? fines,
  }) => Rules(
    currency: currency ?? this.currency,
    shareValue: shareValue ?? this.shareValue,
    maxShares: maxShares ?? this.maxShares,
    socialFund: socialFund ?? this.socialFund,
    chargeBp: chargeBp ?? this.chargeBp,
    loanTimes: loanTimes ?? this.loanTimes,
    maxTerm: maxTerm == null ? this.maxTerm : maxTerm(),
    everyWeeks: everyWeeks ?? this.everyWeeks,
    weekday: weekday ?? this.weekday,
    loanEvery: loanEvery ?? this.loanEvery,
    cycleWeeks: cycleWeeks ?? this.cycleWeeks,
    lateFine: lateFine ?? this.lateFine,
    absentFine: absentFine ?? this.absentFine,
    fines: fines ?? this.fines,
  );
}

enum Attend { present, late, sent, absent }

class Fine {
  const Fine(this.memberId, this.reason, this.amount);
  final String memberId, reason;
  final int amount;
}

class Grant {
  const Grant(this.memberId, this.reason, this.amount);
  final String memberId, reason;
  final int amount;
}

class Loan {
  const Loan({required this.id, required this.memberId, required this.amount, required this.chargeBp, required this.term, required this.issued, required this.meeting, this.payments = const []});

  final String id, memberId;
  final int amount, chargeBp;
  final Term term;
  final DateTime issued;

  /// The meeting number it was given at.
  final int meeting;
  final List<Payment> payments;

  /// Flat on the amount borrowed, for each started month of the term.
  int get charge => chargeFor(amount, chargeBp, term);
  int get total => amount + charge;
  int get paid => payments.fold(0, (s, p) => s + p.amount);
  int get balance => (total - paid).clamp(0, total);
  bool get repaid => balance == 0;
  DateTime get due => term.endFrom(issued);
  bool overdueOn(DateTime day) => !repaid && day.isAfter(due);

  Loan withPayment(Payment p) => Loan(id: id, memberId: memberId, amount: amount, chargeBp: chargeBp, term: term, issued: issued, meeting: meeting, payments: [...payments, p]);
}

class Payment {
  const Payment(this.meeting, this.date, this.amount);
  final int meeting;
  final DateTime date;
  final int amount;
}

/// One meeting's record, as the secretary would write it in the ledger.
class Meeting {
  const Meeting({
    required this.number,
    required this.date,
    required this.loanMeeting,
    this.attendance = const {},
    this.social = const {},
    this.grants = const [],
    this.shares = const {},
    this.repayments = const {},
    this.fines = const [],
    this.loansGiven = const [],
    this.counted,
    this.keys = const [],
  });

  final int number;
  final DateTime date;
  final bool loanMeeting;
  final Map<String, Attend> attendance;

  /// Social fund paid in, by member.
  final Map<String, int> social;
  final List<Grant> grants;

  /// Shares bought, by member.
  final Map<String, int> shares;

  /// Paid towards loans, by loan id.
  final Map<String, int> repayments;
  final List<Fine> fines;

  /// Loan ids given at this meeting.
  final List<String> loansGiven;

  /// What the money counters found in the box at the close.
  final int? counted;

  /// The key holders who locked the box.
  final List<String> keys;

  int get present => attendance.values.where((a) => a == Attend.present || a == Attend.late || a == Attend.sent).length;
  int get sharesBought => shares.values.fold(0, (s, n) => s + n);
}

class Cycle {
  const Cycle({required this.number, required this.start});
  final int number;
  final DateTime start;
}

class Group {
  const Group({
    required this.id,
    required this.name,
    required this.rules,
    required this.cycle,
    this.members = const [],
    this.meetings = const [],
    this.loans = const [],
    this.openingLoanFund = 0,
    this.openingSocial = 0,
    this.access = Access.standard,
    this.audit = const [],
    this.brand = const Brand(),
    this.approvals = Approvals.open,
    this.requests = const [],
  });

  final String id, name;
  final Rules rules;
  final Cycle cycle;
  final List<Member> members;
  final List<Meeting> meetings;
  final List<Loan> loans;

  /// Carried in from the last cycle (the social fund) or from paper, when starting mid-cycle.
  final int openingLoanFund, openingSocial;
  final Access access;

  /// How the app looks for this group.
  final Brand brand;

  /// Append-only; see audit.dart.
  final List<AuditEntry> audit;

  /// Which steps need others to agree, and the requests and votes so far.
  final Approvals approvals;
  final List<Request> requests;

  Member member(String id) => members.firstWhere((m) => m.id == id);
  Loan loan(String id) => loans.firstWhere((l) => l.id == id);

  Group copyWith({
    String? name,
    Rules? rules,
    Cycle? cycle,
    List<Member>? members,
    List<Meeting>? meetings,
    List<Loan>? loans,
    int? openingLoanFund,
    int? openingSocial,
    Access? access,
    List<AuditEntry>? audit,
    Brand? brand,
    Approvals? approvals,
    List<Request>? requests,
  }) => Group(
    id: id,
    name: name ?? this.name,
    rules: rules ?? this.rules,
    cycle: cycle ?? this.cycle,
    members: members ?? this.members,
    meetings: meetings ?? this.meetings,
    loans: loans ?? this.loans,
    openingLoanFund: openingLoanFund ?? this.openingLoanFund,
    openingSocial: openingSocial ?? this.openingSocial,
    access: access ?? this.access,
    audit: audit ?? this.audit,
    brand: brand ?? this.brand,
    approvals: approvals ?? this.approvals,
    requests: requests ?? this.requests,
  );

  /// Whether member [id] may [p]. Admins may do everything.
  bool can(String id, Perm p) => access.of(member(id).level).contains(p);
  bool isAdmin(String id) => member(id).level == Level.admin;
}

enum TermUnit { weeks, months }

/// How long a loan runs: any number of weeks or months the group agrees.
class Term {
  const Term(this.count, [this.unit = TermUnit.weeks]);
  final int count;
  final TermUnit unit;

  /// The day it ends when it starts on [d]. A month ends on the same date, or the month's last day.
  DateTime endFrom(DateTime d) {
    if (unit == TermUnit.weeks) return d.add(Duration(days: 7 * count));
    final last = DateTime(d.year, d.month + count + 1, 0).day;
    return DateTime(d.year, d.month + count, d.day > last ? last : d.day);
  }

  /// Months charged: each started month of four weeks, or each calendar month.
  int get months => unit == TermUnit.months ? count : (count + 3) ~/ 4;

  /// Roughly in days, to compare terms of different units.
  int get days => unit == TermUnit.weeks ? count * 7 : (count * 30.44).round();

  String get label => '$count ${unit == TermUnit.weeks ? 'week' : 'month'}${count == 1 ? '' : 's'}';

  @override
  bool operator ==(Object other) => other is Term && other.count == count && other.unit == unit;
  @override
  int get hashCode => Object.hash(count, unit);
}

/// Flat on the amount borrowed, for each month of the term.
int chargeFor(int amount, int chargeBp, Term term) => amount * chargeBp * term.months ~/ 10000;

enum IdState { missing, unchecked, checked }

/// What the group knows of who a member is. Photos are file references: on the phone until synced, then in storage.
class Identity {
  const Identity({this.nin, this.born, this.lives, this.kin, this.kinPhone, this.photo, this.idFront, this.idBack, this.checkedBy, this.checkedOn});

  /// National ID number (NIN): 14 letters and digits on a Ugandan ID card.
  final String? nin;
  final DateTime? born;

  /// Village or area where they live.
  final String? lives;

  /// Next of kin and their phone.
  final String? kin, kinPhone;
  final String? photo, idFront, idBack;

  /// Member id of the officer who compared the card with the person, and when.
  final String? checkedBy;
  final DateTime? checkedOn;

  bool get complete => nin != null && photo != null && idFront != null;
  IdState get state => !complete ? IdState.missing : (checkedBy == null ? IdState.unchecked : IdState.checked);

  /// The ID number with all but the last four hidden.
  String? get ninMasked => nin == null ? null : '${'•' * (nin!.length - 4)}${nin!.substring(nin!.length - 4)}';

  Identity copyWith({
    String? nin,
    DateTime? born,
    String? lives,
    String? kin,
    String? kinPhone,
    String? photo,
    String? idFront,
    String? idBack,
    String? checkedBy,
    DateTime? checkedOn,
    bool uncheck = false,
  }) => Identity(
    nin: nin ?? this.nin,
    born: born ?? this.born,
    lives: lives ?? this.lives,
    kin: kin ?? this.kin,
    kinPhone: kinPhone ?? this.kinPhone,
    photo: photo ?? this.photo,
    idFront: idFront ?? this.idFront,
    idBack: idBack ?? this.idBack,
    checkedBy: uncheck ? null : (checkedBy ?? this.checkedBy),
    checkedOn: uncheck ? null : (checkedOn ?? this.checkedOn),
  );
}

/// The group's own look: its colour, a short name for under the app icon, and its logo.
class Brand {
  const Brand({this.colour, this.shortName, this.logo});

  /// ARGB; null keeps Imara's green.
  final int? colour;
  final String? shortName;

  /// A file reference to the logo; without one the app shows the group's initials.
  final String? logo;

  Brand copyWith({int? colour, String? shortName, String? logo}) => Brand(colour: colour ?? this.colour, shortName: shortName ?? this.shortName, logo: logo ?? this.logo);
}
