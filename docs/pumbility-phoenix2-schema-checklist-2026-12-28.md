# Pumbility Phoenix 2 schema checklist

[Standalone phase 1 plan](phase-plans/phase-pumbility-phoenix2-schema-2026-12-28.md)

- [x] Review scope, security, data-retirement order, failure and recovery paths.
- [x] Verify identical forward SQL and update seed and version checks.
- [x] Run the new migration's isolated PostgreSQL contract and review the diff.
- [ ] Confirm required checks and merge the owner PR.
- [ ] Verify target, history, dry run, matching deployment and rollback, drained writers
      and reviewed artifact inventories before the guarded transaction.
- [ ] Confirm migration parity and retained data after commit before storage cleanup.
