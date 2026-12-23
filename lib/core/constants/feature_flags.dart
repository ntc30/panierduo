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

  /// Plan Free étendu sans blocage (famille & listes confortables).
  static const PlanEntitlements free = PlanEntitlements(
    tier: PlanTier.free,
    maxHouseholds: 10,
    maxMembersPerHousehold: 20,
    maxActiveLists: 100,
    customCategoriesEnabled: true,
    unlimitedHistoryEnabled: true,
  );

  static const PlanEntitlements pro = PlanEntitlements(
    tier: PlanTier.pro,
    maxHouseholds: 50,
    maxMembersPerHousehold: 100,
    maxActiveLists: 1000,
    customCategoriesEnabled: true,
    unlimitedHistoryEnabled: true,
  );

  static PlanEntitlements forTier(PlanTier tier) =>
      tier == PlanTier.pro ? pro : free;
}
