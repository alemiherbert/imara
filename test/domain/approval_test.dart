import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:imara/data/store.dart';
import 'package:imara/domain/access.dart';
import 'package:imara/domain/approval.dart';
import 'package:imara/domain/audit.dart';
import 'package:imara/domain/model.dart';

void main() {
  late ProviderContainer box;
  GroupStore store() => box.read(groupProvider.notifier);
  Group g() => box.read(groupProvider)!;
  void as(String id) => box.read(sessionProvider.notifier).signIn(id);
  Request last() => g().requests.last;

  setUp(() {
    box = ProviderContainer(overrides: [clockProvider.overrideWithValue(() => DateTime(2026, 12, 24, 9))]);
    store().openDemo(); // two admins, Nakato (m0) and Achieng (m1); standard approvals
  });
  tearDown(() => box.dispose());

  test('an admin change waits for another admin', () {
    expect(store().setLevel('m7', Level.officer), isFalse);
    expect(g().member('m7').level, Level.member);
    expect(g().mayAnswer('m0', last()), isFalse, reason: 'the asker can\u2019t agree');
    expect(g().mayAnswer('m2', last()), isFalse, reason: 'officers aren\u2019t admins');
    as('m1');
    store().answer(last().id, true);
    expect(g().member('m7').level, Level.officer);
    expect(last().outcome, Outcome.agreed);
    expect(firstBreak(g().audit), isNull);
    expect(g().audit.last.what, 'Nansubuga Agnes is now an officer');
    expect(g().audit.last.by, 'm0', reason: 'the change is the asker\u2019s, agreed by others');
  });

  test('no one agrees to a request about themselves', () {
    as('m1');
    store().setLevel('m0', Level.officer);
    expect(g().answerers(last()).map((m) => m.id), isNot(contains('m0')));
    expect(g().tally(last()), Outcome.refused, reason: 'with only two admins, no one is left to agree');
  });

  test('changing the approvals needs agreement too', () {
    expect(store().setApprovals(Approvals.open), isFalse);
    expect(g().approvals.of(Act.access).need, 1);
    as('m1');
    store().answer(last().id, true);
    expect(g().approvals.of(Act.access).alone, isTrue);
  });

  test('small loans go through; large ones need two officers', () {
    expect(g().gateFor(const LoanAsk('m7', 200000, Term(8))), isNull);
    store().askLoan('m8', 450000, const Term(8));
    final id = last().id;
    as('m2');
    store().answer(id, true);
    expect(g().requests.firstWhere((r) => r.id == id).open, isTrue);
    as('m3');
    store().answer(id, true);
    expect(g().loansToGive().map((r) => r.id), contains(id));
  });

  test('enough no answers turn a request down', () {
    as('m2');
    store().saveMember(const Member(id: 'm99', name: 'New Person'));
    final id = last().id;
    final can = g().answerers(last()).map((m) => m.id).toList();
    for (final m in can) {
      as(m);
      store().answer(id, false);
      if (!g().requests.firstWhere((r) => r.id == id).open) break;
    }
    expect(g().requests.firstWhere((r) => r.id == id).outcome, Outcome.refused);
    expect(g().members.any((m) => m.id == 'm99'), isFalse);
  });

  test('a vote passes with more than half of all members', () {
    store().startVote('Hold the end-of-year party');
    final id = last().id;
    expect(g().needed(last()), 11);
    for (var i = 0; i < 11; i++) {
      as('m$i');
      store().answer(id, true);
    }
    expect(g().requests.firstWhere((r) => r.id == id).outcome, Outcome.agreed);
  });

  test('the asker can withdraw, others cannot', () {
    store().setLevel('m7', Level.officer);
    as('m1');
    store().withdraw(last().id);
    expect(last().open, isTrue);
    as('m0');
    store().withdraw(last().id);
    expect(last().outcome, Outcome.withdrawn);
  });
}
