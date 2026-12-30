# Example audit run

What the audit-decisions skill printed on 2026-06-12, run against the `decisions.md` in this directory and the relay codebase. Reproduced verbatim, including the exchange at the end. The log was last audited on 2026-04-20 at `5e2b8f1`; this run rewrote that marker to the one now in the file.

---

## Decision Audit

Audited 7 active decisions (1 superseded skipped). Checked 41 commits since 2026-04-20.

### Holding
- **2026-02-18 — SQLite (better-sqlite3) as the event store** — `src/db/client.ts:9` opens a single file handle and sets `PRAGMA journal_mode = WAL`. `package.json` has `better-sqlite3` and no `pg`, `postgres`, or `ioredis`; `git log -S "postgres"` returns nothing.
- **2026-02-24 — Hand-written SQL, no ORM** — 14 prepared statements across `src/db/events.ts` and `src/db/deliveries.ts`, all literal SQL. No `drizzle`, `prisma`, `typeorm`, or `knex` in `package.json`, and `git log -S "drizzle"` is empty: never tried and reverted, simply never reached for.
- **2026-05-02 — Move raw payloads to an on-disk blob store, keep a pointer in SQLite** — `src/routes/ingest.ts:71` writes through `writePayload` in `src/store/payloads.ts`, and migration `006_payload_pointer.sql` adds `payload_path` and `payload_digest`. Outside the Check but worth knowing: `src/queue/replay.ts:58` still reads `events.payload` directly, so the read side of the migration is unfinished.

### Violated
- **2026-03-12 — Webhook push only, no polling reconciliation** — commit `a4f9c2e` ("Backfill missed Shopify orders", 2026-05-19) added `src/sync.ts`, which runs `setInterval(pollShopifyOrders, 300_000)` at line 88 and is started from `src/index.ts:57`. That is the reconciliation poll the entry rejected, every five minutes instead of nightly.
- **2026-03-27 — Retry with exponential backoff and jitter, 6 attempts, then dead-letter** — `src/queue/retry.ts:23` reads `const MAX_ATTEMPTS = 12`. Commit `7d1e4b0` ("Give flaky endpoints more room", 2026-04-22) changed it from 6. Backoff and full jitter are intact at lines 31-38, but a delivery now reaches the dead-letter table after roughly 4 hours instead of 45 minutes.

### Superseded candidates
- **2026-04-30 — Run the worker in-process, not as a separate service** — commit `0b8c31d` ("Split worker out of the web process", 2026-06-02) added `src/worker/main.ts` and a `Procfile` with separate `web:` and `worker:` entries, and `src/index.ts` no longer starts the loop. The split is complete and deliberate, so this reads as replaced rather than violated, but no entry records the new decision or why.

### Cannot verify
- **2026-04-18 — Ingest request timeout enforced at the edge, not in app code** — the app side holds: no timeout wrapper in `src/routes/ingest.ts` and no timeout option on the Fastify instance in `src/index.ts`. Whether nginx actually enforces the 30-second budget lives in the ops repo. What would settle it: the `proxy_read_timeout` for the `/hooks/` location in the ops repo's nginx config, or one slow request against staging.

### Unlogged changes
- **3c71e5a Replace node-fetch with undici for outbound delivery** — swaps the HTTP client every channel delivers through, and removes `node-fetch` from `package.json`. No entry says why.
- **b90d2f4 Remove the SMS channel stub** — deletes `src/notify/channels/sms.ts` and the `sms` filter in `src/notify/dispatch.ts`, so SMS is now out of scope rather than unfinished. No entry records that.

### Unreviewed entries
- **2026-04-18 — Ingest request timeout enforced at the edge, not in app code** — logged by Claude Code (Opus 5.5), not yet approved

---

Marker updated to `2026-06-12 @ c7e90d4`.

Flip **2026-04-30 — Run the worker in-process** to `superseded`?
Draft entries for the two unlogged changes?

> Not yet on either. The worker split and the undici swap both need Jonas, and I'd rather write those entries with him than have them drafted from diffs.

Left both alone. `decisions.md` is unchanged apart from the marker.
