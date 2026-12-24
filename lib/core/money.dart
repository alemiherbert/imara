// From Inala (alemiherbert/inala, lib/core/money.dart), same owner.
/// Money as whole numbers of the currency's smallest unit: formatting, the short form, and typing it in.
library;

import 'package:flutter/services.dart';

/// Input limits ("Long names and large amounts" in docs/design-harmonisation.md).
abstract final class Limits {
  static const firstName = 20;

  /// Accounts, envelopes, goals, bills, items, people and payees.
  static const name = 32;
  static const note = 200;

  /// Up to 999,999,999,999.
  static const amountDigits = 12;
}

/// The person's currency, from their country (docs/research.md 7e and 7f). Amounts are stored in its smallest unit.
class Currency {
  const Currency(this.code, this.sign, this.decimals);
  final String code;

  /// As people there write it before an amount: "UGX ", "£", "$".
  final String sign;

  /// 0 where no minor unit is in use (the keypad gets "000"); 2 for GBP, USD, EGP (the keypad gets ".").
  final int decimals;

  /// An amount with its sign: "UGX 45,000", "UGX −45,000", "−£7.50".
  String format(int n) => withSign(sign, money(n, decimals: decimals));

  @override
  bool operator ==(Object other) => other is Currency && other.code == code && other.sign == sign && other.decimals == decimals;
  @override
  int get hashCode => Object.hash(code, sign, decimals);
}

int _pow10(int d) => d == 0 ? 1 : 10 * _pow10(d - 1);

/// Smallest units to text: money(1234567) → "1,234,567"; money(75050, decimals: 2) → "750.50".
/// Negatives use a true minus sign: "−20,000". Grouping follows the house style (commas).
String money(int n, {int decimals = 0}) {
  final unit = _pow10(decimals), whole = (n.abs() ~/ unit).toString();
  final b = StringBuffer();
  for (var i = 0; i < whole.length; i++) {
    if (i > 0 && (whole.length - i) % 3 == 0) b.write(',');
    b.write(whole[i]);
  }
  if (decimals > 0) b.write('.${(n.abs() % unit).toString().padLeft(decimals, '0')}');
  return (n < 0 ? '−' : '') + b.toString();
}

/// Puts a currency sign on an amount. A minus goes before a symbol (−£7.50) but after a code (UGX −45,000).
String withSign(String sign, String amount) => amount.startsWith('−') && !sign.endsWith('\u00a0') && !sign.endsWith(' ') ? '−$sign${amount.substring(1)}' : sign + amount;

/// The short form, used when the full amount doesn't fit: 200,000 → "200k", 1,234,567 → "1.2M", 999,999,999,999 → "999B".
/// One decimal below 100, none from 100. Rounds toward zero, so it never shows more money than there is.
/// [n] is in smallest units; with [decimals] the short form is of whole units (£1,234,567.89 → "1.2M").
String moneyShort(int n, {int decimals = 0}) {
  if (decimals > 0) {
    final whole = n ~/ _pow10(decimals);
    return whole.abs() >= 1000 ? moneyShort(whole) : money(n, decimals: decimals);
  }
  final a = n.abs();
  for (final (unit, suffix) in const [(1000000000000, 'T'), (1000000000, 'B'), (1000000, 'M'), (1000, 'k')]) {
    if (a >= unit) {
      final whole = a ~/ unit, tenth = (a * 10 ~/ unit) % 10; // whole numbers only, so no rounding surprises
      final s = whole >= 100 || tenth == 0 ? '$whole' : '$whole.$tenth';
      return (n < 0 ? '−' : '') + s + suffix;
    }
  }
  return money(n);
}

/// Amount fields: digits only, commas as you type, at most [Limits.amountDigits] whole digits,
/// and for a currency with a minor unit one "." and up to [decimals] digits after it ("1,250.5" while typing).
class AmountInputFormatter extends TextInputFormatter {
  AmountInputFormatter({this.decimals = 0});
  final int decimals;
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final raw = newValue.text.replaceAll(RegExp(decimals > 0 ? r'[^0-9.]' : r'[^0-9]'), '');
    if (raw.isEmpty) return TextEditingValue.empty;
    final dot = raw.indexOf('.');
    final wholeDigits = dot < 0 ? raw : raw.substring(0, dot);
    final frac = dot < 0 ? null : raw.substring(dot + 1).replaceAll('.', '');
    if (wholeDigits.length > Limits.amountDigits || (frac != null && frac.length > decimals)) return oldValue;
    final text = money(int.parse(wholeDigits.isEmpty ? '0' : wholeDigits)) + (frac == null ? '' : '.$frac');
    return TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }
}

/// What was typed in an amount field, in the smallest unit: "1,250.5" → 125050 with two decimals; null when empty.
int? typedAmount(String text, {int decimals = 0}) {
  final s = text.replaceAll(',', '').trim();
  if (s.isEmpty || s == '.') return null;
  final [whole, ...rest] = s.split('.');
  final frac = rest.isEmpty ? '' : rest.first;
  return int.tryParse((whole.isEmpty ? '0' : whole) + frac.padRight(decimals, '0').substring(0, decimals));
}

/// An amount as it would be typed: no ".00" on whole amounts, so editing it is easy.
String amountToType(int n, {int decimals = 0}) {
  final s = money(n, decimals: decimals);
  return decimals > 0 && s.endsWith('.${'0' * decimals}') ? s.substring(0, s.length - decimals - 1) : s;
}

/// For a figure inside a sentence: full, or short above twelve characters.
String moneyOrShort(int n, Currency c) {
  final full = money(n, decimals: c.decimals);
  return full.length > 12 ? moneyShort(n, decimals: c.decimals) : full;
}
