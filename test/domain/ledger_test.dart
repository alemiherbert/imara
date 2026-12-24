import 'package:flutter_test/flutter_test.dart';
import 'package:imara/data/demo.dart';
import 'package:imara/domain/ledger.dart';
import 'package:imara/domain/model.dart';

void main() {
  test('demo group balances add up', () {
    final g = demoGroup();
    expect(g.meetings.length, 15);
    // The loan fund never goes below zero after any meeting.
    var fund = g.openingLoanFund;
    for (final m in g.meetings) {
      fund += g.loanFundChange(m);
      expect(fund, greaterThanOrEqualTo(0), reason: 'meeting ${m.number}');
    }
    expect(g.loanFund, fund);
  });

  test('loan charge is flat per started month', () {
    final l = Loan(id: 'a', memberId: 'm', amount: 100000, chargeBp: 1000, term: const Term(12), issued: DateTime(2026), meeting: 1);
    expect(l.charge, 30000);
    expect(l.total, 130000);
  });

  test('share-out divides the whole fund and recovers loans', () {
    final g = demoGroup();
    final s = ShareOut(g);
    expect(s.fund, g.loanFund + g.onLoan);
    final paid = s.rows.fold(0, (a, r) => a + r.net);
    expect(paid + s.remainder, g.loanFund);
    expect(s.remainder, greaterThanOrEqualTo(0));
  });
}

