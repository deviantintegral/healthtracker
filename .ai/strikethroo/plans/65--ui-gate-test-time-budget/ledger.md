# Plan 65 ledger: assertions deleted on purpose

One row per assertion deleted because a package test already holds it, or kept only as a thin wiring assertion. `inventory.sh compare` excuses a missing `assert` row when its message appears on a line of this file. Tasks 4-8 append rows.

| UI class | UI test | Assertion message | Package | Suite | Test | Remaining wiring assertion |
| --- | --- | --- | --- | --- | --- | --- |
