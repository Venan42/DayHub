class PiggyBank {
  const PiggyBank({
    required this.id,
    required this.name,
    required this.stored,
    this.objective,
    this.getUntil,
  });

  final String id;
  final String name;
  final String stored;
  final String? objective;
  final DateTime? getUntil;
}
