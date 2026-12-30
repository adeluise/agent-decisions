# Example

What a decision log and one audit of it look like on a real project after a few months.

The project is fictional: **relay**, a TypeScript service that ingests webhooks from Stripe, GitHub, and Shopify, stores them, and fans them out to email and Slack. Single node, a handful of hard calls behind it — the kind of project where you forget in June why you ruled something out in February.

| File | What it shows |
|------|---------------|
| `decisions.md` | Eight entries over four months, one already `superseded`, one logged by an agent and never approved. |
| `audit-output.md` | One run of the audit-decisions skill over that log: what held, what the code broke, what it couldn't check from here, and two commits that made decisions nobody logged. |

The names, dates, and commit hashes are invented. The drift is not: two of these decisions were quietly violated by ordinary-looking commits, which is the whole reason the audit exists.
