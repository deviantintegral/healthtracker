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
# HealthSync tests for both Fresh Start modes

## Objective
Prove with `FakeHealthGateway` that remove mode deletes the samples HealthTracker wrote and Restore Previous Data writes them back (with and without a pass in between), and that keep mode leaves Health untouched: no deletes, writes or imports, even after a full weight re-read, a Health deletion of a left-behind sample changes nothing, and after Restore Previous Data each sample is in Health once.

## Skills Required
Swift Testing against the HealthSync engine.

## Acceptance Criteria
- [ ] A remove-mode test next to `undoingADeletionThatReachedHealthWritesTheWeightAgain` covers both orders (a sync between Fresh Start and the restore, and none).
- [ ] Keep-mode tests cover later passes, a cleared weight anchor, a deleted left-behind sample, and Restore Previous Data.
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
