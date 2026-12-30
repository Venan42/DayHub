import '../../../../core/errors/failure.dart';

String formatFinanceCurrency(String amount) {
  final cents = _parseFinanceCents(amount);
  if (cents == null) return 'R\$ $amount';
  return _formatFinanceCents(cents);
}

String sumFinanceCurrency(Iterable<String> amounts) {
  final total = amounts.fold<BigInt>(BigInt.zero, (sum, amount) {
    return sum + (_parseFinanceCents(amount) ?? BigInt.zero);
  });
  return _formatFinanceCents(total);
}

BigInt? _parseFinanceCents(String amount) {
  final match = RegExp(r'^([+-]?)(\d+)(?:[.,](\d+))?$').firstMatch(amount);
  if (match == null) return null;
  final fraction = match.group(3) ?? '';
  var cents = BigInt.parse(match.group(2)!) * BigInt.from(100) +
      BigInt.parse(fraction.padRight(2, '0').substring(0, 2));
  if (fraction.length > 2 && int.parse(fraction[2]) >= 5) {
    cents += BigInt.one;
  }
  if (match.group(1) == '-') cents = -cents;
  return cents;
}

String _formatFinanceCents(BigInt cents) {
  final absoluteCents = cents.abs();
  final integerPart = (absoluteCents ~/ BigInt.from(100)).toString();
  final groupedInteger = integerPart.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => '.',
  );
  final fraction = (absoluteCents % BigInt.from(100))
      .toString()
      .padLeft(2, '0');
  return 'R\$ ${cents.isNegative ? '-' : ''}$groupedInteger,$fraction';
}

String financeErrorMessage(Object error) {
  if (error is Failure) return error.message;
  if (error is FormatException) {
    return 'O servidor retornou dados financeiros inválidos.';
  }
  return 'Não foi possível concluir a operação.';
}

String? validateFinanceAmount(String? value) {
  final amount = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
  if (amount == null || amount <= 0) return 'Informe um valor maior que zero.';
  return null;
}

String? validateNonnegativeFinanceAmount(String? value) {
  final amount = double.tryParse((value ?? '').trim().replaceAll(',', '.'));
  if (amount == null || amount < 0) {
    return 'Informe um valor igual ou maior que zero.';
  }
  return null;
}

String normalizeFinanceAmount(String value) {
  return value.trim().replaceAll(',', '.');
}
