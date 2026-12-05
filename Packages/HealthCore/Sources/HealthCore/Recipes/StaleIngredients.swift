/// When a recipe ingredient's stored amount no longer converts against its
/// food's current label: the serving lost its weight, the serving the
/// amount names was renamed or removed, or the label switched between per
/// 100 g and per 100 ml with no serving to bridge them.
///
/// Recalculation keeps such an ingredient's previous values rather than
/// silently dropping it, and the Foods list flags its recipe until the
/// amount is fixed in the recipe editor.
public enum StaleIngredients {
    /// Whether `amount` is stale against the ingredient food's current
    /// label.
    ///
    /// - Parameter basis: the food's current label basis, or `nil` when
    ///   the food was deleted. A deleted food's ingredient keeps its
    ///   snapshot on purpose, so it is never stale.
    public static func isStale(_ amount: EntryAmount, basis: LabelBasis?, servings: [ServingSize]) -> Bool {
        guard let basis else { return false }
        return !ServingScaler.canScale(amount, basis: basis, servings: servings)
    }
}
