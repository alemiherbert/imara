import 'package:flutter_test/flutter_test.dart';
import 'package:imara/data/demo.dart';
import 'package:imara/domain/access.dart';
import 'package:imara/domain/audit.dart';
import 'package:imara/domain/model.dart';

void main() {
  final t0 = DateTime.utc(2026, 12, 1, 9);
  List<AuditEntry> trail(int n) {
    var t = <AuditEntry>[];
    for (var i = 0; i < n; i++) {
      t = append(t, at: t0.add(Duration(minutes: i)), by: 'm0', kind: AuditKind.meeting, what: 'Entry ${i + 1}');
    }
    return t;
  }

  group('audit trail', () {
    test('an untouched trail checks out', () => expect(firstBreak(trail(5)), isNull));

    test('a trail cannot be changed in place', () => expect(() => trail(2).add(trail(1).first), throwsUnsupportedError));

    test('an edited entry shows as broken', () {
      final t = [...trail(4)];
      t[1] = AuditEntry.next(t[0], at: t[1].at, by: 'm0', kind: AuditKind.meeting, what: 'Entry 2, edited');
      expect(firstBreak(t), 2); // entry 3 no longer follows the edited entry 2
    });

    test('a removed entry shows as broken', () => expect(firstBreak([...trail(4)]..removeAt(1)), 1));

    test('reordered entries show as broken', () {
      final t = [...trail(3)];
      final a = t[0];
      t[0] = t[1];
      t[1] = a;
      expect(firstBreak(t), 0);
    });

    test('the demo group has an intact trail', () => expect(firstBreak(demoGroup().audit), isNull));
  });

  group('who can see what', () {
    test('the chair is the admin and sees everything', () {
      final g = demoGroup();
      final chair = g.members.firstWhere((m) => m.roles.contains(Role.chair));
      expect(chair.level, Level.admin);
      for (final p in Perm.values) {
        expect(g.can(chair.id, p), isTrue, reason: p.name);
      }
    });

    test('an ordinary member sees only the totals and meeting records by default', () {
      final g = demoGroup();
      final m = g.members.firstWhere((m) => m.level == Level.member);
      expect({for (final p in Perm.values) if (g.can(m.id, p)) p}, {Perm.groupTotals, Perm.meetingRecords});
    });

    test('an admin can widen what members see', () {
      final a = Access.standard.with_(Level.member, Perm.everyoneSavings, true);
      expect(a.of(Level.member), contains(Perm.everyoneSavings));
      expect(a.of(Level.admin), containsAll(Perm.values));
    });
  });

  group('loan length', () {
    test('weeks and months both work, and months end on the same date', () {
      final d = DateTime(2026, 1, 31);
      expect(const Term(3).endFrom(d), DateTime(2026, 2, 21));
      expect(const Term(1, TermUnit.months).endFrom(d), DateTime(2026, 2, 28));
      expect(const Term(13, TermUnit.months).endFrom(DateTime(2026, 3, 15)), DateTime(2027, 4, 15));
    });

    test('the charge counts started months', () {
      expect(chargeFor(100000, 1000, const Term(6)), 20000); // 6 weeks is 2 months at 10%
      expect(chargeFor(100000, 1000, const Term(5, TermUnit.months)), 50000);
    });
  });
}
