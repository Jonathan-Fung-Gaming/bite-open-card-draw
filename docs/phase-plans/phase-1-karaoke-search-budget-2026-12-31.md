# Phase 1 — Karaoke search budget

Give one party access to the full configured daily YouTube search allowance without treating shared Wi-Fi as one singer. Only the Karaoke Party app consumes this change. No tournament behavior, public grants, queue versions or other applications change.

- [x] Add a bounded expected singer count to karaoke rooms with an eight-singer default. Keep existing room creation and quota functions compatible.
- [x] Add a service-only budget function. Verify active guest or host credentials. Allow only the host to adjust the count. Divide the configured limit by expected singers, rounding up, and retain usage on adjustments. Only guests can spend. Use the room lock, Pacific-day provider guard and existing expiring rate counters so concurrent requests cannot overdraw.
- [x] Test the new function on isolated PostgreSQL with role, credential, boundary and usage assertions, including shared quota exhaustion and host changes. Review the scoped diff.

Apply the additive migration before enabling the new app version. Revert the consumer first on rollback. Leave the compatible function and column dormant until a deliberate forward migration removes them. The user authorized production deployment of the migration and app, with a search limit of 100. Keep all YouTube calls simulated in tests.
