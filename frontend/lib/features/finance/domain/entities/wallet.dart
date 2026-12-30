class Wallet {
  const Wallet({
    required this.id,
    required this.name,
    required this.balance,
    required this.category,
    this.bank,
  });

  final String id;
  final String name;
  final String balance;
  final String category;
  final String? bank;
}
