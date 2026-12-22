/// Modèle freemium prêt pour RevenueCat / Stripe.
enum PlanTier { free, pro }

class PlanEntitlements {
  const PlanEntitlements({
    required this.tier,
    required this.maxHouseholds,
    required this.maxMembersPerHousehold,
    required this.maxActiveLists,
    required this.customCategoriesEnabled,
    required this.unlimitedHistoryEnabled,
  });

  final PlanTier tier;
  final int maxHouseholds;
  final int maxMembersPerHousehold;
  final int maxActiveLists;
  final bool customCategoriesEnabled;
  final bool unlimitedHistoryEnabled;

  bool get isPro => tier == PlanTier.pro;

  static const PlanEntitlements free = PlanEntitlements(
    tier: PlanTier.free,
    maxHouseholds: 1,
    maxMembersPerHousehold: 2,
    maxActiveLists: 3,
    customCategoriesEnabled: false,
    unlimitedHistoryEnabled: false,
  );

  static const PlanEntitlements pro = PlanEntitlements(
    tier: PlanTier.pro,
    maxHouseholds: 10,
    maxMembersPerHousehold: 20,
    maxActiveLists: 100,
    customCategoriesEnabled: true,
    unlimitedHistoryEnabled: true,
  );

  static PlanEntitlements forTier(PlanTier tier) =>
      tier == PlanTier.pro ? pro : free;
}
