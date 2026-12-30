import 'package:flutter_test/flutter_test.dart';
import 'package:frontend/features/finance/presentation/utils/finance_presentation_helpers.dart';

void main() {
  test('sums financial amounts without floating-point drift', () {
    expect(sumFinanceCurrency(['0.10', '0.20', '1000.05']), 'R\$ 1.000,35');
  });
}
