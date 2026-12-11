"""Stop 1 projection against the bar, from the baseline in evaluation-report.md
(run 48666529541, measure.sh output). Run: python3 project-stop1.py"""

IPHONE = {"testHandMadeRecipeMethodAndLink": 110.2, "testImportFromPhotosAndAPageWithoutARecipe": 212.0,
          "testDefaultNameWithoutAppleIntelligenceDeletedFoodAndCancel": 49.8, "testTypedNameIsKept": 36.9}
MACOS = {"testHandMadeRecipeMethodAndLink": 68.5, "testImportFromPhotosAndAPageWithoutARecipe": 69.7,
         "testDefaultNameWithoutAppleIntelligenceDeletedFoodAndCancel": 18.6, "testTypedNameIsKept": 23.1}
POOL = {"iPhone": 872.2, "macOS": 397.0}

SCENARIOS = [
    ("Ledger (firm): no whole test qualifies", []),
    ("Generous: testHandMadeRecipeMethodAndLink", ["testHandMadeRecipeMethodAndLink"]),
    ("Planning's best case: all four", list(IPHONE)),
]

for name, tests in SCENARIOS:
    print(name)
    for platform, seconds in (("iPhone", IPHONE), ("macOS", MACOS)):
        saved = sum(seconds[t] for t in tests)
        share = 100 * saved / POOL[platform]
        verdict = "meets" if len(tests) >= 2 and share >= 25 else "misses"
        print(f"  {platform}: {len(tests)} retired, {saved:.1f} s of {POOL[platform]} s = {share:.1f}% -> {verdict} the bar")
