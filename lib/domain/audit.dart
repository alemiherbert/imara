/// The audit trail: an append-only list of everything done to the group's records.
///
/// Nothing in the app edits or removes an entry; a mistake is put right by a new entry.
/// Each entry carries a fingerprint (SHA-256) of its own content and of the entry before it,
/// so a changed, removed or reordered entry no longer matches and the trail shows as broken.
library;

import 'dart:convert';

import 'package:crypto/crypto.dart';

enum AuditKind { group, meeting, loan, member, rules, access, approval }

class AuditEntry {
  const AuditEntry._(this.seq, this.at, this.by, this.kind, this.what, this.detail, this.prev, this.hash);

  final int seq;
  final DateTime at;

  /// Member id of whoever did it.
  final String by;
  final AuditKind kind;

  /// One line, e.g. "Closed meeting 15".
  final String what;

  /// The figures behind it, e.g. "Shares 122,000 · Lent 750,000 · Counted 1,397,000".
  final String detail;
  final String prev, hash;

  static String _digest(int seq, DateTime at, String by, AuditKind kind, String what, String detail, String prev) =>
      sha256.convert(utf8.encode([seq, at.toUtc().toIso8601String(), by, kind.name, what, detail, prev].join('\u001f'))).toString();

  /// The next entry after [last] (null for the first).
  static AuditEntry next(AuditEntry? last, {required DateTime at, required String by, required AuditKind kind, required String what, String detail = ''}) {
    final seq = (last?.seq ?? 0) + 1;
    final prev = last?.hash ?? '';
    return AuditEntry._(seq, at, by, kind, what, detail, prev, _digest(seq, at, by, kind, what, detail, prev));
  }

  String get short => hash.substring(0, 8);
}

/// The position of the first entry that no longer matches its fingerprint, or null when the trail is intact.
int? firstBreak(List<AuditEntry> trail) {
  var prev = '';
  for (var i = 0; i < trail.length; i++) {
    final e = trail[i];
    if (e.seq != i + 1 || e.prev != prev || e.hash != AuditEntry._digest(e.seq, e.at, e.by, e.kind, e.what, e.detail, e.prev)) return i;
    prev = e.hash;
  }
  return null;
}

/// Adds to a trail; the only way an entry is ever made.
List<AuditEntry> append(List<AuditEntry> trail, {required DateTime at, required String by, required AuditKind kind, required String what, String detail = ''}) =>
    List.unmodifiable([...trail, AuditEntry.next(trail.isEmpty ? null : trail.last, at: at, by: by, kind: kind, what: what, detail: detail)]);
