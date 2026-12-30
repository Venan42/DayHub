class CreditCard {
  const CreditCard({
    required this.id,
    required this.name,
    required this.bank,
    required this.limit,
    required this.closingDay,
    required this.dueDay,
    required this.lastFour,
    required this.expirationDate,
  });

  final String id;
  final String name;
  final String bank;
  final String limit;
  final int closingDay;
  final int dueDay;
  final String lastFour;
  final DateTime expirationDate;
}
