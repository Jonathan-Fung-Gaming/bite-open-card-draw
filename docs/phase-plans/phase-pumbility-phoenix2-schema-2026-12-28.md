# Pumbility Phoenix 2 schema, standalone phase 1

## Scope and sequence

Retire the archived mix from the shared Pumbility database. Keep the existing active
Phoenix 2 row and published generation. Restrict future mix keys and upstream names to
`phoenix2` and `Phoenix2`. This phase changes no tournament tables, routes, voting
rules, credentials or browser behavior.

1. Add the consuming app's reviewed `20261228010000_phoenix2_only.sql` to the schema
   owner. Preserve the original schema migration and the identity of the active mix.
2. Correct the schema and empty-install rollback assertions that currently require two
   seeds. Keep the documented disposable rollback guard aligned with its SQL.
3. Register an isolated PostgreSQL 17 fixture and focused checks in
   `supabase/migration-tests.json`. Verify the empty install, constraint, access
   restrictions, populated cleanup, retained rows and transaction rollback. Follow the
   migration-only exception in `AGENTS.md`.
4. Review the diff, record evidence in the [checklist](../pumbility-phoenix2-schema-checklist-2026-12-28.md)
   and phase status, and gate merge on the new migration's CI.

## Deployment and recovery

Confirm the target and inspect history and dry-run output. Apply only this migration.
For populated databases, first publish and smoke-test the matching Phoenix 2 deployment
and its rollback, drain writers, and verify the exact artifact keep and retire inventories.
Pass both manifests, their required verification settings and the migration in one
transaction. Verify retained data and migration history before commit. Any guard failure
requires rollback and investigation. Defer storage deletion until after commit and
verification. Use a compatible Phoenix 2 deployment for application rollback. Recovery
of deleted rows after commit requires a verified backup or corrective migration.

## Plan review

The server remains authoritative under the product spec and validation checklist.
Exclusive locks can stall writers. Coordinate the cutover and keep manifests private.
An unverified populated install must stop. The empty-install compensating procedure
cannot recover populated data. The release operator owns target verification, history
parity and post-merge confirmation.
