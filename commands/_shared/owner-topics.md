# Shared module — owner topics

A plan question reaches the operator only when one of its answers, the default included, would make
the build do one of the things in the table below. Settle every other question yourself. Take its
default; with no default, take the narrower build that leaves unrequested work out. Record each settled
question as a `blocks: no`, `defaulted` row of the plan's `## Open questions`, and give each question
you ask the key it hits.

| key | the build would |
|-----|-----------------|
| `schema` | add or change a table, column, index or migration, or backfill, fix or delete existing records |
| `data_flow` | send data to an outside service the project does not use yet, or a new kind of personal data between systems |
| `personal_data` | change what personal data is collected, how long it is kept, or who it is shared with |
| `auth` | change who can log in, how they log in, or who may see or change what |
| `package` | add a library, package, paid plan, new account or API key |
| `money` | set or change a price, charge, payment flow, refund or paid outside call |
| `irreversible` | do something in production that a revert cannot undo |
| `design` | show users a new screen or look that no approved design covers |
| `public_contract` | change an API field, endpoint or event that a shipped app version or another repository reads |
| `user_messaging` | send email, push or notifications to real users that the project does not send yet |
| `owner_input` | need a file, account, contract detail or value that only the owner holds and you cannot find |
| `contradicts` | contradict the brief, a success criterion or a recorded answer of the operator; ask with the change question of `owner-answers.md` |

Adding an address for a service already in use is not `data_flow`. Wording that describes current
behaviour is not `personal_data`. Showing prices that already exist is not `money`.
