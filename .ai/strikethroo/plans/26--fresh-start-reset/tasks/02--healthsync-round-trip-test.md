---
id: 2
group: "healthsync"
dependencies: [1]
status: "completed"
created: 2026-12-04
skills:
  - swift-testing
complexity_score: 4
---
# HealthSync Fresh Start round-trip test

## Objective
Prove with `FakeHealthGateway` that samples HealthTracker wrote are deleted after Fresh Start and written again after the safety copy is restored, with and without a sync pass in between.

## Skills Required
Swift Testing against the HealthSync engine.

## Acceptance Criteria
- [ ] A test next to `undoingADeletionThatReachedHealthWritesTheWeightAgain` covers both orders (a sync between Fresh Start and the restore, and none).
- [ ] `swift test --package-path Packages/HealthSync` passes on a Mac VM or CI.

Use your internal Todo tool to track these and keep on track.

## Technical Requirements
`Packages/HealthSync/Tests`, `FakeHealthGateway`, `BackupService.freshStart`, `restorePrevious`.

## Input Dependencies
Task 1.

## Output Artifacts
A HealthSync test.

## Implementation Notes
<details>
Follow the existing undo-deletion test's setup. Use a temporary `SafetyBackupStore` directory.

Test philosophy: write a few tests, mostly integration. Test custom logic, critical workflows, edge cases and error conditions. Don't test framework functionality, trivial CRUD or obvious behaviour. Combine scenarios.
</details>
