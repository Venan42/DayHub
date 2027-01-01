enum PlanBucket {
  essential('Essencial', 'essencial'),
  personal('Pessoal', 'personal');

  const PlanBucket(this.label, this.walletName);

  final String label;
  final String walletName;
}

class BucketSummary {
  const BucketSummary({
    required this.limit,
    required this.planned,
    required this.paid,
    required this.available,
  });

  factory BucketSummary.fromJson(Map<String, dynamic> json) => BucketSummary(
    limit: json['limit'] as String,
    planned: json['planned'] as String,
    paid: json['paid'] as String,
    available: json['available'] as String,
  );

  final String limit;
  final String planned;
  final String paid;
  final String available;

  BucketSummary copyWith({
    String? limit,
    String? planned,
    String? paid,
    String? available,
  }) => BucketSummary(
    limit: limit ?? this.limit,
    planned: planned ?? this.planned,
    paid: paid ?? this.paid,
    available: available ?? this.available,
  );
}

class PlanItem {
  const PlanItem({
    required this.id,
    required this.description,
    required this.bucket,
    required this.amount,
    required this.paid,
    this.paidWithoutWallet = false,
    this.subscriptionId,
  });

  factory PlanItem.fromJson(Map<String, dynamic> json) => PlanItem(
    id: json['id'] as String,
    description: json['description'] as String,
    bucket: PlanBucket.values.byName(json['bucket'] as String),
    amount: json['amount'] as String,
    paid: json['paid'] as bool,
    paidWithoutWallet: json['paid_without_wallet'] as bool? ?? false,
    subscriptionId: json['subscription_id'] as String?,
  );

  final String id;
  final String description;
  final PlanBucket bucket;
  final String amount;
  final bool paid;
  final bool paidWithoutWallet;
  final String? subscriptionId;
}

class Plan {
  const Plan({
    required this.id,
    required this.expectedAmount,
    required this.paidTotal,
    required this.available,
    required this.reserveAmount,
    required this.essential,
    required this.personal,
    required this.items,
    this.essentialPercent = 50,
    this.personalPercent = 30,
  });

  factory Plan.fromJson(Map<String, dynamic> json) => Plan(
    id: json['id'] as String,
    expectedAmount: json['expected_amount'] as String,
    paidTotal: json['paid_total'] as String,
    available: json['available'] as String,
    reserveAmount: json['reserve_amount'] as String,
    essential: BucketSummary.fromJson(
      json['essential'] as Map<String, dynamic>,
    ),
    personal: BucketSummary.fromJson(json['personal'] as Map<String, dynamic>),
    items: (json['items'] as List<dynamic>)
        .map((item) => PlanItem.fromJson(item as Map<String, dynamic>))
        .toList(),
    essentialPercent: json['essential_percent'] as int? ?? 50,
    personalPercent: json['personal_percent'] as int? ?? 30,
  );

  final String id;
  final String expectedAmount;
  final String paidTotal;
  final String available;
  final String reserveAmount;
  final BucketSummary essential;
  final BucketSummary personal;
  final List<PlanItem> items;
  final int essentialPercent;
  final int personalPercent;

  BucketSummary summaryOf(PlanBucket bucket) =>
      bucket == PlanBucket.essential ? essential : personal;

  Plan copyWith({
    String? id,
    String? expectedAmount,
    String? paidTotal,
    String? available,
    String? reserveAmount,
    BucketSummary? essential,
    BucketSummary? personal,
    List<PlanItem>? items,
    int? essentialPercent,
    int? personalPercent,
  }) => Plan(
    id: id ?? this.id,
    expectedAmount: expectedAmount ?? this.expectedAmount,
    paidTotal: paidTotal ?? this.paidTotal,
    available: available ?? this.available,
    reserveAmount: reserveAmount ?? this.reserveAmount,
    essential: essential ?? this.essential,
    personal: personal ?? this.personal,
    items: items ?? this.items,
    essentialPercent: essentialPercent ?? this.essentialPercent,
    personalPercent: personalPercent ?? this.personalPercent,
  );
}
