part of '../event_policy.dart';

class MoneyAmount {
  const MoneyAmount.inPaise(this.inPaise);

  final int inPaise;

  MoneyAmount plus(MoneyAmount other) =>
      MoneyAmount.inPaise(math.max(0, inPaise + other.inPaise));

  bool get isFree => inPaise == 0;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MoneyAmount && other.inPaise == inPaise;

  @override
  int get hashCode => inPaise.hashCode;

  @override
  String toString() => 'MoneyAmount.inPaise($inPaise)';
}

class EventDemandPricingRule {
  const EventDemandPricingRule({
    required this.pricedCohortId,
    required this.balancingCohortId,
    required this.stepAdjustment,
    required this.maxAdjustment,
    this.freeSkew = 1,
    this.demandStep = 1,
  });

  final String pricedCohortId;
  final String balancingCohortId;
  final MoneyAmount stepAdjustment;
  final MoneyAmount maxAdjustment;
  final int freeSkew;
  final int demandStep;

  MoneyAmount adjustmentFor({
    required String cohortId,
    required EventRosterSnapshot roster,
    bool includeRequestedAttendee = true,
  }) {
    if (cohortId != pricedCohortId) return const MoneyAmount.inPaise(0);

    final pricedDemand =
        roster.interestCountFor(pricedCohortId) +
        (includeRequestedAttendee ? 1 : 0);
    final balancingDemand = roster.interestCountFor(balancingCohortId);
    final excessDemand = pricedDemand - balancingDemand - freeSkew;
    if (excessDemand <= 0) return const MoneyAmount.inPaise(0);

    final steps = (excessDemand / math.max(1, demandStep)).ceil();
    return MoneyAmount.inPaise(
      math.min(maxAdjustment.inPaise, stepAdjustment.inPaise * steps),
    );
  }

  factory EventDemandPricingRule.fromJson(Map<String, dynamic> json) {
    return EventDemandPricingRule(
      pricedCohortId:
          _stringValue(json['pricedCohortId']) ??
          EventCohortIds.menInterestedInWomen,
      balancingCohortId:
          _stringValue(json['balancingCohortId']) ??
          EventCohortIds.womenInterestedInMen,
      stepAdjustment: MoneyAmount.inPaise(
        _intValue(json['stepAdjustmentInPaise'], fallback: 0),
      ),
      maxAdjustment: MoneyAmount.inPaise(
        _intValue(json['maxAdjustmentInPaise'], fallback: 0),
      ),
      freeSkew: _intValue(json['freeSkew'], fallback: 1),
      demandStep: _intValue(json['demandStep'], fallback: 1),
    );
  }

  Map<String, Object?> toJson() => {
    'pricedCohortId': pricedCohortId,
    'balancingCohortId': balancingCohortId,
    'stepAdjustmentInPaise': stepAdjustment.inPaise,
    'maxAdjustmentInPaise': maxAdjustment.inPaise,
    'freeSkew': freeSkew,
    'demandStep': demandStep,
  };
}

/// Early-bird pricing: every guest's price goes up by [step] for each
/// [placesPerStep] places taken, by at most [maxIncrease] in all.
class EventFillPricing {
  const EventFillPricing({
    required this.step,
    required this.maxIncrease,
    required this.placesPerStep,
  });

  final MoneyAmount step;
  final MoneyAmount maxIncrease;
  final int placesPerStep;

  /// What it adds for a guest booking the next place, as Functions'
  /// `fillPriceIncreaseInPaise` works it out.
  MoneyAmount increaseFor(int placesTaken) => MoneyAmount.inPaise(
    math.min(
      maxIncrease.inPaise,
      step.inPaise * (math.max(0, placesTaken) ~/ placesPerStep),
    ),
  );

  EventFillPricing copyWith({
    MoneyAmount? step,
    MoneyAmount? maxIncrease,
    int? placesPerStep,
  }) => EventFillPricing(
    step: step ?? this.step,
    maxIncrease: maxIncrease ?? this.maxIncrease,
    placesPerStep: placesPerStep ?? this.placesPerStep,
  );

  /// Null when it is off or an amount cannot be used.
  static EventFillPricing? tryFromJson(Object? json) {
    final map = _mapValue(json);
    if (map == null) return null;
    final step = _intValue(map['stepInPaise'], fallback: 0);
    final maxIncrease = _intValue(map['maxIncreaseInPaise'], fallback: 0);
    final placesPerStep = _intValue(map['placesPerStep'], fallback: 0);
    if (step <= 0 || maxIncrease <= 0 || placesPerStep <= 0) return null;
    return EventFillPricing(
      step: MoneyAmount.inPaise(step),
      maxIncrease: MoneyAmount.inPaise(maxIncrease),
      placesPerStep: placesPerStep,
    );
  }

  Map<String, Object?> toJson() => {
    'stepInPaise': step.inPaise,
    'maxIncreaseInPaise': maxIncrease.inPaise,
    'placesPerStep': placesPerStep,
  };

  @override
  bool operator ==(Object other) =>
      other is EventFillPricing &&
      other.step == step &&
      other.maxIncrease == maxIncrease &&
      other.placesPerStep == placesPerStep;

  @override
  int get hashCode => Object.hash(step, maxIncrease, placesPerStep);
}

class EventPricingPolicy {
  const EventPricingPolicy({
    required this.basePrice,
    this.cohortAdjustments = const {},
    this.demandPricingRules = const [],
    this._fillPricing,
  });

  const EventPricingPolicy.fixed(MoneyAmount basePrice)
    : this(basePrice: basePrice);

  final MoneyAmount basePrice;
  final Map<String, MoneyAmount> cohortAdjustments;
  final List<EventDemandPricingRule> demandPricingRules;
  final EventFillPricing? _fillPricing;

  /// Early-bird pricing, or null when it is off, on a free event, and beside
  /// demand pricing, which already moves the price.
  EventFillPricing? get fillPricing =>
      basePrice.isFree || hasDemandPricing ? null : _fillPricing;

  /// The increase early-bird pricing has reached for the next place.
  MoneyAmount fillIncreaseFor(int placesTaken) =>
      fillPricing?.increaseFor(placesTaken) ?? const MoneyAmount.inPaise(0);

  EventPriceQuote quoteFor({
    required EventCohort cohort,
    required EventRosterSnapshot roster,
  }) {
    final cohortAdjustment =
        cohortAdjustments[cohort.id] ?? const MoneyAmount.inPaise(0);
    final demandAdjustment = demandPricingRules.fold(
      const MoneyAmount.inPaise(0),
      (total, rule) =>
          total.plus(rule.adjustmentFor(cohortId: cohort.id, roster: roster)),
    );
    final fillIncrease = fillIncreaseFor(roster.totalBooked);
    final finalAmount = basePrice
        .plus(cohortAdjustment)
        .plus(demandAdjustment)
        .plus(fillIncrease);

    return EventPriceQuote(
      basePrice: basePrice,
      cohort: cohort,
      cohortAdjustment: cohortAdjustment,
      demandAdjustment: demandAdjustment,
      fillIncrease: fillIncrease,
      finalAmount: finalAmount,
    );
  }

  bool get hasDemandPricing => demandPricingRules.isNotEmpty;

  factory EventPricingPolicy.fromJson(Map<String, dynamic> json) {
    return EventPricingPolicy(
      basePrice: MoneyAmount.inPaise(
        _intValue(json['basePriceInPaise'], fallback: 0),
      ),
      cohortAdjustments: _intMap(
        json['cohortAdjustmentsInPaise'],
      ).map((key, value) => MapEntry(key, MoneyAmount.inPaise(value))),
      demandPricingRules: _listValue(json['demandPricingRules'])
          .map(_mapValue)
          .whereType<Map<String, dynamic>>()
          .map(EventDemandPricingRule.fromJson)
          .toList(growable: false),
      fillPricing: EventFillPricing.tryFromJson(json['fillPricing']),
    );
  }

  Map<String, Object?> toJson() => {
    'basePriceInPaise': basePrice.inPaise,
    'cohortAdjustmentsInPaise': cohortAdjustments.map(
      (key, value) => MapEntry(key, value.inPaise),
    ),
    'demandPricingRules': demandPricingRules
        .map((rule) => rule.toJson())
        .toList(growable: false),
    'fillPricing': ?fillPricing?.toJson(),
  };
}

class EventPriceQuote {
  const EventPriceQuote({
    required this.basePrice,
    required this.cohort,
    required this.cohortAdjustment,
    required this.demandAdjustment,
    required this.fillIncrease,
    required this.finalAmount,
  });

  final MoneyAmount basePrice;
  final EventCohort cohort;
  final MoneyAmount cohortAdjustment;
  final MoneyAmount demandAdjustment;
  final MoneyAmount fillIncrease;
  final MoneyAmount finalAmount;
}

extension _EventPricingPolicyX on EventPricingPolicy {
  EventPricingPolicy copyWithDemandRule(EventDemandPricingRule? rule) {
    if (rule == null) return this;
    return EventPricingPolicy(
      basePrice: basePrice,
      cohortAdjustments: cohortAdjustments,
      demandPricingRules: [rule],
    );
  }

  EventPricingPolicy copyWithFillPricing(EventFillPricing? fill) =>
      EventPricingPolicy(
        basePrice: basePrice,
        cohortAdjustments: cohortAdjustments,
        demandPricingRules: demandPricingRules,
        fillPricing: fill,
      );
}
