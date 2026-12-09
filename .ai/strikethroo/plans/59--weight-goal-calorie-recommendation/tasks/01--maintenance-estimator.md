---
id: 1
group: "healthcore-goals"
dependencies: []
status: "completed"
created: 2026-12-09
skills:
  - swift
  - unit-testing
complexity_score: 5
execution_profile: "standard-implementation"
---
# HealthCore: goal types, trend-on-day and MaintenanceEstimator

## Objective
Add HealthCore's `Goals/` folder with the pure input types (`WeightGoalRecord`, `BodyProfile`, sex enum), the named constants, a public trend-weight-on-a-day API on `WeightSeries`, and `MaintenanceEstimator` (learned estimate preferred, else Mifflin-St Jeor × 1.2, else nil with the missing reason), with Linux tests.

## Skills Required
Swift (Foundation only) and swift-testing on Linux.

## Acceptance Criteria
- [ ] `Packages/HealthCore/Sources/HealthCore/Goals/` exists with `WeightGoalRecord` (goal kg, start kg, optional target `LoggedDay`), `BodyProfile` (optional birth date, `BodySex` female/male/notSet, optional height cm) and one `GoalConstants` (or similar) type holding 7,700 kcal/kg, 28/21/14 days, 1.2, floors 1,200/1,500, 1% per week, 0.5 kg reached tolerance, 2-year projection cap, each with a source comment.
- [ ] `WeightSeries` exposes the trend weight on a day (public), reusing its private `smoothed` values; the chart's behaviour is unchanged.
- [ ] `MaintenanceEstimator` returns kcal/day plus source (`.learned` / `.formula`) or an unavailable reason listing what's missing (birth date, height, trend weight, too little data; sex is optional).
- [ ] Learned: 28 complete days before today; mean (food − Active Energy) over days with food logged (no Active Energy record = 0) minus trend change × 7,700 ÷ days spanned; only with ≥21 logged days and weigh-ins spanning ≥14 days of the window.
- [ ] Formula: (10 × kg + 6.25 × cm − 5 × age + s) × 1.2, s = +5 / −161 / −78, trend weight on today, age on today.
- [ ] Tests (numbers computed by a script, not by hand) cover: 35-year-old woman 165 cm 70 kg ≈ 1,674.3; 28 days of 2,000 kcal food, 300 Active Energy, trend falling 1 kg ≈ 1,975; too few logged days falls back to formula; no profile and too little data → unavailable with reasons; gappy weigh-ins (<14 day span) fall back.
- [ ] `cd Packages/HealthCore && swift test` passes with no warnings.

## Technical Requirements
HealthCore must not import Apple-only frameworks. Reuse `LoggedDay` and `WeightSeries` (`Trends/WeightTrend.swift`). Inputs should be plain values (per-day food kcal and Active Energy dictionaries keyed by `LoggedDay`, weigh-ins, profile, today, time zone) so HealthStore can feed them.

## Input Dependencies
None.

## Output Artifacts
Goal types, constants, `WeightSeries` trend-on-day API and `MaintenanceEstimator`, used by tasks 2, 3, 5.

## Implementation Notes
<details>
Test philosophy: write a few tests, mostly integration. Test custom business logic, critical workflows, edge cases and integration points; not framework behaviour, trivial getters/setters or obvious code. Combine related scenarios into one test where it reads well.

- Read `Trends/WeightTrend.swift` and `Daily/DailyCalculations.swift` first. `WeightSeries.make` builds `smoothed` from all weigh-ins; a learned estimate needs trend values at the window's start and end, so expose something like `public func trendKilograms(on day: LoggedDay) -> Double?` (the existing private `trend(on:)`). The estimator can build its own `WeightSeries.make(buckets: [], weighIns:…)` if that's the simplest way to get the same smoothing; don't write a second EMA.
- "Weigh-ins span 14 days of the window": the first and last weigh-in days inside the 28-day window are ≥14 days apart (define it precisely in a doc comment and test it).
- Trend change over the window: trend at the window's end minus trend at its start; document the choice; divide by the days in the window (28).
- Age: full years between birth date and today in the given calendar/time zone.
- Compute expected numbers with a small script (e.g. `python3 -c`) and compare with tolerances.
- Follow PRE_TASK_EXECUTION's RED → GREEN.
</details>
