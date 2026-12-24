/// Who can see and do what. An admin decides, per level; each member has one level.
library;

import 'model.dart';

enum Level { admin, officer, member }

extension LevelName on Level {
  String get label => switch (this) { Level.admin => 'Admin', Level.officer => 'Officer', Level.member => 'Member' };
  String get plural => switch (this) { Level.admin => 'Admins', Level.officer => 'Officers', Level.member => 'Members' };
}

/// What a level may be allowed. Admins always have all of these and also set access.
/// Everyone always sees their own savings and loans.
enum Perm {
  groupTotals,
  everyoneSavings,
  everyoneLoans,
  identities,
  meetingRecords,
  auditTrail,
  runMeetings,
  editMembers,
  editRules,
}

extension PermName on Perm {
  bool get isSee => index <= Perm.auditTrail.index;

  /// As it reads after "can": "see everyone’s loans", "run meetings".
  String get phrase => '${isSee ? 'see ' : ''}${label[0].toLowerCase()}${label.substring(1)}';
  String get label => switch (this) {
        Perm.groupTotals => 'The group fund',
        Perm.everyoneSavings => 'Everyone\u2019s savings',
        Perm.everyoneLoans => 'Everyone\u2019s loans',
        Perm.identities => 'Photos and ID details',
        Perm.meetingRecords => 'Meeting records',
        Perm.auditTrail => 'The audit trail',
        Perm.runMeetings => 'Run meetings',
        Perm.editMembers => 'Add and edit members',
        Perm.editRules => 'Change the rules',
      };
}

class Access {
  const Access({required this.officer, required this.member});
  final Set<Perm> officer, member;

  static const standard = Access(
    officer: {Perm.groupTotals, Perm.everyoneSavings, Perm.everyoneLoans, Perm.identities, Perm.meetingRecords, Perm.auditTrail, Perm.runMeetings, Perm.editMembers},
    member: {Perm.groupTotals, Perm.meetingRecords},
  );

  Set<Perm> of(Level l) => switch (l) { Level.admin => Perm.values.toSet(), Level.officer => officer, Level.member => member };

  Access with_(Level l, Perm p, bool on) {
    Set<Perm> f(Set<Perm> s) => on ? {...s, p} : ({...s}..remove(p));
    return switch (l) {
      Level.officer => Access(officer: f(officer), member: member),
      Level.member => Access(officer: officer, member: f(member)),
      Level.admin => this,
    };
  }
}

/// The level a member gets when none was set: the chair runs the group, other office holders help.
Level defaultLevel(Member m) =>
    m.roles.contains(Role.chair) ? Level.admin : (m.title != null ? Level.officer : Level.member);
