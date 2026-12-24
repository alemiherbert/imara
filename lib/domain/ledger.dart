/// The group's arithmetic: what is in the box, what each member holds, what they may borrow, and the share-out.
library;

import 'model.dart';

extension Ledger on Group {
  int get totalShares => meetings.fold(0, (s, m) => s + m.sharesBought);

  int sharesOf(String memberId) => meetings.fold(0, (s, m) => s + (m.shares[memberId] ?? 0));
  int savingsOf(String memberId) => sharesOf(memberId) * rules.shareValue;
  int socialOf(String memberId) => meetings.fold(0, (s, m) => s + (m.social[memberId] ?? 0));
  int finesOf(String memberId) => meetings.fold(0, (s, m) => s + m.fines.where((f) => f.memberId == memberId).fold(0, (a, f) => a + f.amount));

  /// The member's loan that is still being repaid (one at a time).
  Loan? openLoanOf(String memberId) {
    for (final l in loans.reversed) {
      if (l.memberId == memberId && !l.repaid) return l;
    }
    return null;
  }

  List<Loan> loansOf(String memberId) => loans.where((l) => l.memberId == memberId).toList();

  /// Cash in the loan fund (the box's loan-fund bag) after every meeting so far.
  int get loanFund => openingLoanFund + meetings.fold(0, (s, m) => s + loanFundChange(m));

  int get socialFund => openingSocial + meetings.fold(0, (s, m) => s + socialChange(m));

  /// Owed on open loans, service charge included.
  int get onLoan => loans.fold(0, (s, l) => s + l.balance);

  int loanFundChange(Meeting m) {
    final shares = m.sharesBought * rules.shareValue;
    final repaid = m.repayments.values.fold(0, (s, v) => s + v);
    final fines = m.fines.fold(0, (s, f) => s + f.amount);
    final given = m.loansGiven.fold(0, (s, id) => s + loan(id).amount);
    return shares + repaid + fines - given;
  }

  int socialChange(Meeting m) =>
      m.social.values.fold(0, (s, v) => s + v) - m.grants.fold(0, (s, g) => s + g.amount);

  /// How much the member may borrow now: their savings times the rule, less what they owe, and no more than the box holds.
  int loanCap(String memberId, {int? available}) {
    if (openLoanOf(memberId) != null) return 0;
    final cap = savingsOf(memberId) * rules.loanTimes;
    final box = available ?? loanFund;
    return cap < box ? cap : box;
  }

  int get meetingsHeld => meetings.length;

  /// The date of the next meeting: a meeting interval after the last one, or the first meeting day on or after the cycle start.
  DateTime get nextMeetingDate {
    if (meetings.isNotEmpty) return meetings.last.date.add(Duration(days: 7 * rules.everyWeeks));
    var d = cycle.start;
    while (d.weekday != rules.weekday) {
      d = d.add(const Duration(days: 1));
    }
    return d;
  }

  int get nextMeetingNumber => meetings.length + 1;
  bool get nextIsLoanMeeting => nextMeetingNumber % rules.loanEvery == 0;

  /// The week of the cycle the next meeting falls in.
  int get week => nextMeetingDate.difference(cycle.start).inDays ~/ 7 + 1;
  DateTime get cycleEnd => cycle.start.add(Duration(days: rules.cycleWeeks * 7));

  List<Loan> overdueOn(DateTime day) => loans.where((l) => l.overdueOn(day)).toList();
}

/// End of cycle: open loans are recovered from the borrower's shares, then the loan fund is divided by the shares.
class ShareOut {
  ShareOut(this.group) {
    final g = group;
    final shares = g.totalShares;
    // What is still owed comes back as a deduction from that member's payout; the fund counts it as if repaid.
    final owed = g.onLoan;
    fund = g.loanFund + owed;
    perShare = shares == 0 ? 0 : fund / shares;
    var paidOut = 0;
    rows = [
      for (final m in g.members)
        () {
          final s = g.sharesOf(m.id);
          final gross = (s * perShare).floor();
          final debt = g.openLoanOf(m.id)?.balance ?? 0;
          final net = gross - debt;
          paidOut += net;
          return ShareOutRow(m, s, g.savingsOf(m.id), gross, debt, net);
        }(),
    ];
    // A member who owes more than their shares are worth pays the difference in; it all balances to the box.
    remainder = g.loanFund - paidOut;
  }

  final Group group;
  late final int fund;

  /// Value of one share at share-out.
  late final double perShare;
  late final List<ShareOutRow> rows;

  /// Left after rounding down each payout; it goes to the social fund.
  late final int remainder;

  double get growth => group.rules.shareValue == 0 ? 0 : perShare / group.rules.shareValue - 1;
}

class ShareOutRow {
  const ShareOutRow(this.member, this.shares, this.saved, this.gross, this.debt, this.net);
  final Member member;
  final int shares, saved, gross, debt, net;
  int get profit => gross - saved;

  /// Owes more than the shares are worth: pays the difference in at share-out.
  bool get paysIn => net < 0;
}
