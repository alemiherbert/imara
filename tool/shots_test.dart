// Renders every screen to PNG, on both platforms, light and dark, with real fonts:
//   flutter test tool/shots_test.dart    (writes build/shots/<platform>-<brightness>/*.png)
// The iPhone renders use Inter in place of San Francisco, which can't be shipped; the proportions are close.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:imara/app.dart';
import 'package:imara/data/store.dart';
import 'package:imara/domain/access.dart';
import 'package:imara/domain/draft.dart';
import 'package:imara/domain/ledger.dart';
import 'package:imara/domain/model.dart';
import 'package:imara/ui/kit.dart';
import 'package:imara/ui/theme.dart';

Future<void> shoot(WidgetTester tester, String file) => tester.runAsync(() async {
      final layer = tester.binding.renderViews.first.debugLayer! as OffsetLayer;
      final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File(file)
        ..createSync(recursive: true)
        ..writeAsBytesSync(png!.buffer.asUint8List());
    });

var _fonts = false;
Future<void> loadFonts() async {
  if (_fonts) return;
  _fonts = true;
  final flutter = '${Platform.resolvedExecutable.split(RegExp(r'[\\/]bin[\\/]cache')).first}/bin/cache/artifacts/material_fonts';
  final pub = '${Platform.environment['HOME']}/.pub-cache/hosted/pub.dev';
  final cupertino = Directory(pub).listSync().whereType<Directory>().firstWhere((d) => d.path.contains('cupertino_icons-')).path;
  for (final (family, files) in [
    ('Roboto', ['$flutter/Roboto-Regular.ttf', '$flutter/Roboto-Medium.ttf', '$flutter/Roboto-Bold.ttf']),
    ('MaterialIcons', ['$flutter/MaterialIcons-Regular.otf']),
    ('RobotoFlex', ['assets/fonts/RobotoFlex.ttf']),
    ('Inter', ['tool/fonts/Inter.ttf']),
    ('packages/cupertino_icons/CupertinoIcons', ['$cupertino/assets/CupertinoIcons.ttf']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.sublistView(File(f).readAsBytesSync())));
    }
    await loader.load();
  }
}

final today = DateTime(2026, 12, 24);

/// A meeting half way through, filled in the way a secretary would.
Draft filled(Group g, {bool partRoll = false}) {
  final att = <String, Attend>{};
  for (final (i, m) in g.members.indexed) {
    if (partRoll && i >= 14) continue;
    att[m.id] = switch (m.id) { 'm5' => Attend.late, 'm12' => Attend.absent, 'm17' => Attend.sent, _ => Attend.present };
  }
  const pattern = [3, 5, 2, 4, 5, 1, 3, 0, 5, 2, 4, 3, 5, 2, 1, 4, 3, 5, 2, 4];
  final open = g.loans.where((l) => !l.repaid).toList();
  return Draft(
    number: g.nextMeetingNumber,
    date: g.nextMeetingDate,
    loanMeeting: g.nextIsLoanMeeting,
    attendance: att,
    shares: {for (final (i, m) in g.members.indexed) if (att[m.id] != Attend.absent && i < 12) m.id: pattern[i]},
    repayments: {for (final l in open.take(3)) l.id: 20000},
    fines: [const Fine('m8', 'Phone ringing', 500)],
    loans: [const NewLoan('m4', 60000, Term(8))],
    counted: null,
    keys: const {'m6', 'm9'},
  );
}

void main() {
  for (final platform in [TargetPlatform.iOS, TargetPlatform.android]) {
    for (final b in [Brightness.light, Brightness.dark]) {
      final set = '${platform == TargetPlatform.iOS ? 'ios' : 'android'}-${b.name}';
      testWidgets(set, (tester) async {
        await loadFonts();
        iosFontForTests = 'Inter';
        tester.platformDispatcher.platformBrightnessTestValue = b;
        tester.view.devicePixelRatio = 2;
        tester.view.physicalSize = const Size(390, 844) * 2;
        final pad = platform == TargetPlatform.iOS ? const FakeViewPadding(top: 47 * 2, bottom: 34 * 2) : const FakeViewPadding(top: 24 * 2, bottom: 24 * 2);
        tester.view.padding = pad;
        tester.view.viewPadding = pad;
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearAllTestValues();
        });

        final container = ProviderContainer(overrides: [todayProvider.overrideWithValue(today)]);
        addTearDown(container.dispose);
        await tester.pumpWidget(UncontrolledProviderScope(container: container, child: ImaraApp(platform: platform)));
        await tester.pumpAndSettle();
        final dir = 'build/shots/$set';
        await shoot(tester, '$dir/01-welcome.png');
        container.read(routerProvider).push('/setup');
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/19-setup.png');
        container.read(routerProvider).pop();
        await tester.pumpAndSettle();

        container.read(groupProvider.notifier).openDemo();
        await tester.pumpAndSettle();
        final router = container.read(routerProvider);
        Future<void> at(String path, String name, {bool push = true}) async {
          push ? router.push(path) : router.go(path);
          await tester.pumpAndSettle();
          await shoot(tester, '$dir/$name.png');
          if (push) {
            router.pop();
            await tester.pumpAndSettle();
          }
        }

        await shoot(tester, '$dir/02-home.png');
        await at('/members', '03-members', push: false);
        await at('/members/m11', '04-member');
        await at('/loans', '05-loans', push: false);
        await at('/loans/l3', '06-loan');
        await at('/', '02-home', push: false);
        await at('/meetings', '07-meetings');
        await at('/meetings/12', '08-meeting-record');
        await at('/shareout', '09-shareout');
        await at('/rules', '10-rules');
        // The group's own fines: edit one, then add one; each change waits for others to agree.
        router.push('/rules');
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Phone ringing'), 200, scrollable: find.byType(Scrollable).last);
        await tester.ensureVisible(find.text('Phone ringing'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Phone ringing'));
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/43-sheet-fine.png');
        await tester.enterText(find.byType(EditableText).last, '1000');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Save'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Add a fine'), 200, scrollable: find.byType(Scrollable).last);
        await tester.ensureVisible(find.text('Add a fine'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Add a fine'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(EditableText).first, 'Missing a meeting duty');
        await tester.enterText(find.byType(EditableText).last, '3000');
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/44-sheet-fine-new.png');
        Navigator.of(tester.element(find.byType(Scrollable).last)).pop();
        await tester.pumpAndSettle();
                await tester.drag(find.byType(Scrollable).last, const Offset(0, 2000));
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/45-fine-asked.png');
        router.pop();
        await tester.pumpAndSettle();
        await at('/access', '24-access');
        await at('/audit', '25-audit');
        await at('/look', '26-look');

        // Approvals and votes.
        await at('/approvals', '33-approvals');
        await at('/approvals/r5', '34-request');
        await at('/approvals/r2', '35-request-decided');
        await at('/approvals-setup', '36-approvals-setup');
        router.push('/approvals-setup');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Loans').last);
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/37-sheet-gate.png');
        Navigator.of(tester.element(find.byType(Scrollable).last)).pop();
        await tester.pumpAndSettle();
        router.pop();
        await tester.pumpAndSettle();
        router.push('/approvals');
        await tester.pumpAndSettle();
        await tester.tap(find.byWidgetPredicate((w) => w is BarAction && w.tooltip == 'Start a vote'));
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/38-sheet-vote.png');
        Navigator.of(tester.element(find.byType(Scrollable).last)).pop();
        await tester.pumpAndSettle();
        router.pop();
        await tester.pumpAndSettle();
        // An officer agrees to a loan; it then waits to be given at the meeting.
        container.read(sessionProvider.notifier).signIn('m3');
        await at('/approvals/r4', '39-request-loan');
        container.read(groupProvider.notifier).answer('r4', true);
        await at('/approvals/r4', '40-request-agreed');
        container.read(sessionProvider.notifier).signIn('m0');
        await tester.pumpAndSettle();

        // A member's ID details, and the form that captures them.
        router.push('/members/m17');
        await tester.pumpAndSettle();
        await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -260));
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/27-member-id.png');
        await tester.tap(find.byWidgetPredicate((w) => w is BarAction && w.tooltip == 'Edit'));
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/28-member-form.png');
        Navigator.of(tester.element(find.byType(Scrollable).last)).pop();
        await tester.pumpAndSettle();
        router.pop();
        await tester.pumpAndSettle();

        // The meeting, step by step.
        final g = container.read(groupProvider)!;
        final store = container.read(meetingProvider.notifier);
        store.set(filled(g, partRoll: true));
        router.push('/meeting');
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/11-meeting-roll.png');
        final d = filled(g);
        final steps = d.steps(g);
        for (final (i, s) in steps.indexed.skip(1)) {
          store.set(d.copyWith(step: i, counted: s == Stage.close ? () => d.expected(g) : null));
          await tester.pumpAndSettle();
          await shoot(tester, '$dir/${12 + i - 1}-meeting-${s.name}.png');
        }
        // Sheets.
        Future<void> sheet(String tap, String name, {String? then, String? thenName}) async {
          await tester.tap(find.text(tap).last);
          await tester.pumpAndSettle();
          await shoot(tester, '$dir/$name.png');
          if (then != null) {
            await tester.tap(find.text(then).last);
            await tester.pumpAndSettle();
            await shoot(tester, '$dir/$thenName.png');
          }
          Navigator.of(tester.element(find.byType(Scrollable).last)).pop();
          await tester.pumpAndSettle();
        }
        store.set(d.copyWith(step: steps.indexOf(Stage.loans)));
        await tester.pumpAndSettle();
        await sheet('Give a loan', '21-sheet-pick-member', then: 'Achieng Grace', thenName: '22-sheet-loan');
        // Any loan length: the Other chip.
        await tester.tap(find.text('Give a loan').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Achieng Grace').last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Other').last);
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/29-sheet-term.png');
        Navigator.of(tester.element(find.byType(Scrollable).last)).pop();
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.byType(Scrollable).last)).pop();
        await tester.pumpAndSettle();
        store.set(d.copyWith(step: steps.indexOf(Stage.repay)));
        await tester.pumpAndSettle();
        await sheet('Apio Betty', '23-sheet-amount');
        router.pop();
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/20-home-in-progress.png');

        // What an ordinary member sees.
        store.discard();
        final gg = container.read(groupProvider)!;
        final member = gg.members.firstWhere((m) => m.level == Level.member && gg.openLoanOf(m.id) != null);
        container.read(sessionProvider.notifier).signIn(member.id);
        await at('/', '30-member-home', push: false);
        await at('/members', '31-member-members', push: false);
        await at('/loans', '32-member-loans', push: false);
        container.read(sessionProvider.notifier).signIn('m8');
        await at('/approvals/r3', '41-vote');
        await at('/loans', '42-member-asked', push: false);
        router.go('/');
        await tester.pumpAndSettle();
      });
    }
  }

  // The admin's computer screen.
  for (final b in [Brightness.light, Brightness.dark]) {
    testWidgets('desk-${b.name}', (tester) async {
      await loadFonts();
      tester.platformDispatcher.platformBrightnessTestValue = b;
      tester.view.devicePixelRatio = 1.5;
      tester.view.physicalSize = const Size(1440, 900) * 1.5;
      addTearDown(() {
        tester.view.reset();
        tester.platformDispatcher.clearAllTestValues();
      });
      final container = ProviderContainer(overrides: [todayProvider.overrideWithValue(today)]);
      addTearDown(container.dispose);
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const ImaraApp(platform: TargetPlatform.android)));
      await tester.pumpAndSettle();
      container.read(groupProvider.notifier).openDemo();
      await tester.pumpAndSettle();
      final router = container.read(routerProvider);
      final dir = 'build/shots/desk-${b.name}';
      for (final (path, name) in [
        ('/', '01-home'),
        ('/members', '02-members'),
        ('/loans', '03-loans'),
        ('/desk/audit', '04-audit'),
        ('/desk/access', '05-access'),
        ('/desk/look', '06-look'),
        ('/desk/settings', '07-settings'),
      ]) {
        router.go(path);
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/$name.png');
      }
      router.push('/members/m17');
      await tester.pumpAndSettle();
      await shoot(tester, '$dir/08-member.png');
      for (final (path, name) in [('/desk/approvals', '09-approvals'), ('/desk/approvals/r5', '10-request'), ('/desk/approvals-setup', '11-approvals-setup')]) {
        router.go(path);
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/$name.png');
      }
    });
  }

  // Tablets: an iPad upright, an Android tablet on its side.
  for (final (name, platform, size, ratio) in [('ipad', TargetPlatform.iOS, const Size(820, 1180), 2.0), ('tablet', TargetPlatform.android, const Size(1280, 800), 1.5)]) {
    for (final b in [Brightness.light, Brightness.dark]) {
      testWidgets('$name-${b.name}', (tester) async {
        await loadFonts();
        iosFontForTests = 'Inter';
        tester.platformDispatcher.platformBrightnessTestValue = b;
        tester.view.devicePixelRatio = ratio;
        tester.view.physicalSize = size * ratio;
        final pad = FakeViewPadding(top: (platform == TargetPlatform.iOS ? 24 : 24) * ratio, bottom: (platform == TargetPlatform.iOS ? 20 : 0) * ratio);
        tester.view.padding = pad;
        tester.view.viewPadding = pad;
        addTearDown(() {
          tester.view.reset();
          tester.platformDispatcher.clearAllTestValues();
        });
        final container = ProviderContainer(overrides: [todayProvider.overrideWithValue(today)]);
        addTearDown(container.dispose);
        await tester.pumpWidget(UncontrolledProviderScope(container: container, child: ImaraApp(platform: platform)));
        await tester.pumpAndSettle();
        container.read(groupProvider.notifier).openDemo();
        await tester.pumpAndSettle();
        final router = container.read(routerProvider);
        final dir = 'build/shots/$name-${b.name}';
        for (final (path, file) in [
          ('/', '01-home'),
          ('/members', '02-members'),
          ('/loans', '03-loans'),
          ('/desk/approvals', '04-approvals'),
          ('/desk/approvals/r5', '05-request'),
          ('/desk/access', '06-access'),
          ('/desk/audit', '07-audit'),
        ]) {
          router.go(path);
          await tester.pumpAndSettle();
          await shoot(tester, '$dir/$file.png');
        }
        router.go('/');
        await tester.pumpAndSettle();
        final g = container.read(groupProvider)!;
        final d = filled(g);
        container.read(meetingProvider.notifier).set(d.copyWith(step: d.steps(g).indexOf(Stage.shares)));
        router.push('/meeting');
        await tester.pumpAndSettle();
        await shoot(tester, '$dir/08-meeting.png');
        router.pop();
        await tester.pumpAndSettle();
      });
    }
  }
}
