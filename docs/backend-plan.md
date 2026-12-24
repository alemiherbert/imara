# Imara backend plan

Draft, 24 Dec 2026. Nothing here is built or signed up for yet.

## Shape

- **Database and sign-in: Supabase.** Postgres, with sign-in by phone number and a one-time SMS code. One Supabase project serves every group; each table carries `group_id`, and row-level security keeps each group's rows to its own members.
- **API: Hono on Cloudflare Workers.** The existing charissystems/imara backend is already Hono, so it moves to Workers with little change. Workers holds the payment webhooks and anything that needs a secret key.
- **Files: Cloudflare R2.** Group logos, member photos and ID card photos. ID photos go in a private bucket and are only served through short-lived signed links to members whose level allows `identities`.
- **Web admin:** the same Flutter app built for the web, served from Cloudflare Pages. It already switches to a sidebar and tables on a wide screen.

## Who can see what

- The app's levels (admin, officer, member) and the per-level permission sets live in a `group_access` table.
- Row-level security policies check the same permissions, so a member who opens the API directly sees no more than the app shows them.

## Audit trail that nobody can edit

- `audit_log` table: `seq, group_id, at, by, kind, what, detail, prev_hash, hash`.
- Row-level security allows insert only. A trigger rejects every `update` and `delete`, for every role including the service role.
- Each entry's hash is SHA-256 of its fields and the previous hash, as in the app (`lib/domain/audit.dart`). A nightly job re-checks every chain and alerts if one breaks.
- Entries are written by the database itself, in the same transaction as the change, so a change can't happen without its entry.

## Each group's own look

- Inside the app: name, colour and logo come from the group's row and apply at sign-in. This works today in the app.
- On the home screen and in the stores: the app's icon and name are fixed per build. A group that wants its own icon and store listing gets its own build from the same code (a build flavour), published under that group's name. That is a paid extra, since each listing needs its own review and upkeep.

## Pricing per member

- Price per active member per month, billed to the group. A member counts as active in a month if they were on the register at any meeting that month.
- Metered from the `members` and `meetings` tables; invoiced monthly; paid by mobile money through the chosen payment service.
- Suggested tiers to test with pilot groups: a free trial cycle, then a flat price per member, with a minimum per group.

## Member ID details (KYC)

- Stored: photo, national ID number (NIN), date of birth, where they live, next of kin, card photos, and who checked the card in person.
- The NIN is never written to the audit trail; entries say only that it was added or changed.
- Uganda's Data Protection and Privacy Act, 2019 applies. Before launch: register with the Personal Data Protection Office, write a privacy notice, get each member's consent when their ID is captured, and set how long ID photos are kept after a member leaves.

## Payments

- Waiting on the choice of payment service. Yo! Payments is the suggestion, with Eversend as a fallback.
