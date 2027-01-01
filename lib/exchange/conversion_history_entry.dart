import 'dart:convert';

class ConversionHistoryEntry {
  const ConversionHistoryEntry({
    required this.from,
    required this.to,
    required this.amount,
    required this.result,
  });

  final String from;
  final String to;
  final String amount;
  final String result;

  bool hasSameInput(ConversionHistoryEntry other) =>
      from == other.from && to == other.to && amount == other.amount;

  String encode() =>
      jsonEncode({'from': from, 'to': to, 'amount': amount, 'result': result});

  static ConversionHistoryEntry? decode(String encoded) {
    try {
      final data = jsonDecode(encoded);
      if (data case {
        'from': final String from,
        'to': final String to,
        'amount': final String amount,
        'result': final String result,
      }) {
        final value = double.tryParse(amount);
        final currencyCode = RegExp(r'^[A-Z]{3}$');
        if (currencyCode.hasMatch(from) &&
            currencyCode.hasMatch(to) &&
            value != null &&
            value.isFinite &&
            value > 0 &&
            result.endsWith(' $to')) {
          return ConversionHistoryEntry(
            from: from,
            to: to,
            amount: amount,
            result: result,
          );
        }
      }
    } on FormatException {
      // An unreadable entry does not prevent the rest of the history loading.
    }
    return null;
  }
}
