/// A meeting while it is being held: the steps fill this in, Close turns it into a [Meeting].
library;

import 'ledger.dart';
import 'model.dart';

enum Stage { roll, social, shares, repay, fines, loans, close }

extension StageName on Stage {
  String get label => switch (this) {
        Stage.roll => 'Roll call',
        Stage.social => 'Social fund',
        Stage.shares => 'Shares',
        Stage.repay => 'Repayments',
        Stage.fines => 'Fines',
        Stage.loans => 'New loans',
        Stage.close => 'Close the box',
      };
}

class NewLoan {
  const NewLoan(this.memberId, this.amount, this.term);
  final String memberId;
  final int amount;
  final Term term;
}

class Draft {
  const Draft({
    required this.number,
    required this.date,
    required this.loanMeeting,
    this.attendance = const {},
    this.unpaidSocial = const {},
    this.grants = const [],
    this.shares = const {},
    this.repayments = const {},
    this.waived = const {},
    this.fines = const [],
    this.loans = const [],
    this.counted,
    this.keys = const {},
    this.step = 0,
  });

  factory Draft.next(Group g) => Draft(number: g.nextMeetingNumber, date: g.nextMeetingDate, loanMeeting: g.nextIsLoanMeeting);

  final int number;
  final DateTime date;
  final bool loanMeeting;
  final Map<String, Attend> attendance;

  /// Present members who didn't pay the social fund today.
  final Set<String> unpaidSocial;
  final List<Grant> grants;
  final Map<String, int> shares;
  final Map<String, int> repayments;

  /// Lateness and absence fines the group let off (member ids).
  final Set<String> waived;

  /// Other fines given in the meeting.
  final List<Fine> fines;
  final List<NewLoan> loans;
  final int? counted;
  final Set<String> keys;

  /// The step the meeting is on, so it can be continued where it was left.
  final int step;

  bool here(String id) => switch (attendance[id]) { Attend.present || Attend.late || Attend.sent => true, _ => false };

  List<Stage> steps(Group g) => [
        Stage.roll,
        Stage.social,
        Stage.shares,
        if (g.loans.any((l) => !l.repaid)) Stage.repay,
        Stage.fines,
        if (loanMeeting) Stage.loans,
        Stage.close,
      ];

  /// Fines that follow from the roll call: lateness and absence, unless let off.
  List<Fine> autoFines(Group g) => [
        for (final m in g.members)
          if (attendance[m.id] == Attend.late && !waived.contains(m.id))
            Fine(m.id, 'Lateness', g.rules.lateFine)
          else if (attendance[m.id] == Attend.absent && !waived.contains(m.id))
            Fine(m.id, 'Absence', g.rules.absentFine),
      ];

  List<Fine> allFines(Group g) => [...autoFines(g), ...fines];

  Map<String, int> social(Group g) => {
        for (final m in g.members)
          if (here(m.id) && !unpaidSocial.contains(m.id)) m.id: g.rules.socialFund,
      };

  int socialIn(Group g) => social(g).values.fold(0, (s, v) => s + v);
  int grantsOut() => grants.fold(0, (s, x) => s + x.amount);
  int sharesTotal() => shares.values.fold(0, (s, v) => s + v);
  int sharesIn(Group g) => sharesTotal() * g.rules.shareValue;
  int repaidIn() => repayments.values.fold(0, (s, v) => s + v);
  int finesIn(Group g) => allFines(g).fold(0, (s, f) => s + f.amount);
  int loansOut() => loans.fold(0, (s, l) => s + l.amount);

  /// The loan fund before any new loans: what can be lent today.
  int available(Group g) => g.loanFund + sharesIn(g) + repaidIn() + finesIn(g);

  /// What the loan-fund bag should hold at the close.
  int expected(Group g) => available(g) - loansOut();
  int socialExpected(Group g) => g.socialFund + socialIn(g) - grantsOut();

  int get marked => attendance.length;

  Draft copyWith({
    Map<String, Attend>? attendance,
    Set<String>? unpaidSocial,
    List<Grant>? grants,
    Map<String, int>? shares,
    Map<String, int>? repayments,
    Set<String>? waived,
    List<Fine>? fines,
    List<NewLoan>? loans,
    int? Function()? counted,
    Set<String>? keys,
    int? step,
  }) =>
      Draft(
        number: number,
        date: date,
        loanMeeting: loanMeeting,
        attendance: attendance ?? this.attendance,
        unpaidSocial: unpaidSocial ?? this.unpaidSocial,
        grants: grants ?? this.grants,
        shares: shares ?? this.shares,
        repayments: repayments ?? this.repayments,
        waived: waived ?? this.waived,
        fines: fines ?? this.fines,
        loans: loans ?? this.loans,
        counted: counted != null ? counted() : this.counted,
        keys: keys ?? this.keys,
        step: step ?? this.step,
      );

  /// Writes the meeting into the group: the record, the new loans, and the repayments on each loan.
  Group closeInto(Group g) {
    var loans = [
      for (final l in g.loans)
        repayments[l.id] != null && repayments[l.id]! > 0 ? l.withPayment(Payment(number, date, repayments[l.id]!)) : l,
    ];
    final given = <String>[];
    for (final n in this.loans) {
      final id = 'l${loans.length + 1}';
      loans.add(Loan(id: id, memberId: n.memberId, amount: n.amount, chargeBp: g.rules.chargeBp, term: n.term, issued: date, meeting: number));
      given.add(id);
    }
    final meeting = Meeting(
      number: number,
      date: date,
      loanMeeting: loanMeeting,
      attendance: attendance,
      social: social(g),
      grants: grants,
      shares: {for (final e in shares.entries) if (e.value > 0) e.key: e.value},
      repayments: {for (final e in repayments.entries) if (e.value > 0) e.key: e.value},
      fines: allFines(g),
      loansGiven: given,
      counted: counted,
      keys: keys.toList(),
    );
    return g.copyWith(meetings: [...g.meetings, meeting], loans: loans);
  }
}
