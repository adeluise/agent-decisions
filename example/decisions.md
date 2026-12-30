<!-- Append-only log of decisions: why each big choice was made, what was rejected, and how to check it still holds.

Entry format:

### YYYY-MM-DD — [The decision, as a short statement]
**Status:** active
**Who:** [Name of the person who made or approved it, or the agent's product name followed by "unreviewed", such as "Claude Code, unreviewed"; add the model in parentheses only if the agent knows it]
**Why:** [What drove the decision. Two sentences at most.]
**Rejected:** [What was considered and passed over, and why. Two sentences at most.]
**Check:** [What must stay true in this repo for the decision to hold, or "none" for a process decision]
**Ref:** [short commit hash when decided]

Status is `active` or `superseded`. The Status line is the only part of an existing entry that may ever be edited.

One other line is maintained rather than appended: a `<!-- last-audited: YYYY-MM-DD @ hash -->` marker directly under the `# Decisions` heading, written by the audit-decisions skill. -->

# Decisions
<!-- last-audited: 2026-06-12 @ c7e90d4 -->

### 2026-02-18 — SQLite (better-sqlite3) as the event store
**Status:** active
**Who:** Maya Okafor
**Why:** relay runs on one box, and ingest is append-heavy and strictly ordered. SQLite in WAL mode handles the projected peak of about 400 events/min with nothing extra to operate.
**Rejected:** Postgres: backups, connections, and a second deploy target are too much for a single-node service. Redis Streams: fast, but we need to query old events by provider and status months later.
**Check:** No `pg`, `postgres`, or `ioredis` in `package.json`, and `src/db/client.ts` opens only the one SQLite file.
**Ref:** a1b2c3d

### 2026-02-21 — Store raw provider payloads inline in `events.payload`
**Status:** superseded
**Who:** Maya Okafor
**Why:** One write path: the whole event sits in the row it belongs to. Replay is a `SELECT`, and the payload can't drift from its metadata.
**Rejected:** Object storage from day one. It adds a second dependency and failure mode before we know our payload volume.
**Check:** Payload text is written only to the `events.payload` column.
**Ref:** 4d7e019

### 2026-02-24 — Hand-written SQL, no ORM
**Status:** active
**Who:** Jonas Lindqvist
**Why:** The service has about a dozen queries and their shape is stable. An ORM buys nothing there, and literal SQL stays greppable.
**Rejected:** Drizzle: closest fit, but its migrations and type ceremony cost more than twelve queries are worth. Prisma: a query engine binary and a schema DSL just to own one SQLite file.
**Check:** No `drizzle`, `prisma`, `typeorm`, or `knex` in `package.json`, and every query in `src/db/` is literal SQL.
**Ref:** 9e31c8b

### 2026-03-12 — Webhook push only, no polling reconciliation
**Status:** active
**Who:** Maya Okafor
**Why:** All three providers deliver at least once and can replay anything we miss, and the unique index on `(provider, provider_event_id)` makes duplicates harmless. Polling would double our API quota use and create a second source of truth about which events exist.
**Rejected:** A nightly reconciliation poll against each provider's list endpoint. It would hide dropped events when the real fix is in ingest.
**Check:** Nothing in `src/` polls a provider on a timer or schedule: no `setInterval` or cron job calling a provider list endpoint.
**Ref:** 2f6a4e7

### 2026-03-27 — Retry with exponential backoff and jitter, 6 attempts, then dead-letter
**Status:** active
**Who:** Jonas Lindqvist
**Why:** Most delivery failures are transient and clear within six attempts over roughly 45 minutes; anything longer is structural and should surface. Full jitter keeps a burst of failures from retrying in one synchronized wave.
**Rejected:** Unbounded retry: nothing ever reaches the dead-letter table, so real failures stay hidden. Fixed 5-minute interval: simpler, but every retry lands at once.
**Check:** `MAX_ATTEMPTS` in `src/queue/retry.ts` is 6, the backoff keeps its jitter, and failed deliveries reach the dead-letter table.
**Ref:** 6b0d5f2

### 2026-04-18 — Ingest request timeout enforced at the edge, not in app code
**Status:** active
**Who:** Claude Code (Opus 5.5), unreviewed
**Why:** The 30-second budget on `POST /hooks/:provider` belongs in one place, nginx in the ops repo. The proxy can stop a hung socket, which a handler timeout can't.
**Rejected:** A per-request timeout wrapper in `src/routes/ingest.ts`. It looks like defense in depth but is a second number that will drift from the first.
**Check:** No timeout wrapper in `src/routes/ingest.ts`, and no timeout option on the Fastify instance in `src/index.ts`.
**Ref:** 8c5e1a3

### 2026-04-30 — Run the worker in-process, not as a separate service
**Status:** active
**Who:** Jonas Lindqvist
**Why:** One process, one deploy, one log stream. The worker is idle most of the time at our volume, so a separate service would add a deploy target we don't need yet.
**Rejected:** BullMQ on Redis. A queue may be right eventually, but it adds Redis to a service built around one box and one file.
**Check:** One process entry point: no `worker:` line in a `Procfile`, no `src/worker/` directory, and no `bullmq` in `package.json`.
**Ref:** f3a8b62

### 2026-05-02 — Move raw payloads to an on-disk blob store, keep a pointer in SQLite
**Status:** active
**Who:** Maya Okafor
**Why:** The database hit 8.4 GB and nightly backups passed 20 minutes, almost all of it payload text we rarely read. Moving payloads to disk with a path and SHA-256 digest in the row cuts it to roughly 300 MB and adds a corruption check.
**Rejected:** Compressing the inline column: rows become unreadable from the `sqlite3` CLI, which is how we debug. Truncating payloads past 30 days: it breaks replay, which is what the event store is for.
**Check:** Ingest writes payloads through `src/store/payloads.ts`, never into `events.payload`, and every stored payload has a `payload_digest`.
**Ref:** 7e2c9d4
