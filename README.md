# bankai-handbooks

The **single canonical source** of the Bankai handbooks — the numbered, citable canon every
Bankai-consuming repository is built and reviewed against (`CON-13`).

| Family | Where | Prefix |
|---|---|---|
| Governance constitution | [`CONSTITUTION.md`](CONSTITUTION.md) | `CON-{n}` |
| UZF cross-platform architecture | [`handbooks/uzf-core.md`](handbooks/uzf-core.md) | `UZF-{n}` |
| Security baseline | [`handbooks/security-baseline.md`](handbooks/security-baseline.md) | `SEC-{n}` |
| UX baseline | [`handbooks/ux-baseline.md`](handbooks/ux-baseline.md) | `UX-{n}` |
| Release policy | [`handbooks/release-policy.md`](handbooks/release-policy.md) | `REL-{n}` |
| Quality baseline | [`handbooks/quality-baseline.md`](handbooks/quality-baseline.md) | `QA-{n}` |
| Spec authoring | [`handbooks/spec/authoring.md`](handbooks/spec/authoring.md) | `SP-{n}` |
| SwiftUI + TCA stack | [`handbooks/stacks/swiftui-tca-uzf-v2/`](handbooks/stacks/swiftui-tca-uzf-v2/) | `SW-{n}` |
| Jetpack Compose stack | [`handbooks/stacks/compose-uzf-v2/`](handbooks/stacks/compose-uzf-v2/) | `KT-{n}` |
| React + Redux Toolkit stack | [`handbooks/stacks/react-uzf-v1/`](handbooks/stacks/react-uzf-v1/) | `RC-{n}` |
| Bankai machinery (self-review) | [`handbooks/stacks/bankai-machinery/`](handbooks/stacks/bankai-machinery/) | `BC-{n}` |
| Port rulings (stack to stack) | [`handbooks/ports/`](handbooks/ports/INDEX.md) | `PT-{n}` (one global counter) |
| Shared agent conventions | [`CONVENTIONS.md`](CONVENTIONS.md) | — (no rule ids; the output shape every agent follows) |

Start at [`handbooks/INDEX.md`](handbooks/INDEX.md) — the manifest that says which handbooks load
for a repo — and [`handbooks/stack-matrix.md`](handbooks/stack-matrix.md), the scenario registry.
The handbook set version is [`handbooks/VERSION`](handbooks/VERSION).

## Where this sits

Bankai is four components. **Hatsu** ([`zheref/hatsu`](https://github.com/zheref/hatsu)) is the
local agentic plane; **Nen** ([`zheref/nen`](https://github.com/zheref/nen)) is the deterministic
CLI; **Akatsuki** is the CI delivery/governance plane; **this repository** is the canon all three
cite and every consumer mirrors. A consumer never authors canon — it carries a generated, pinned,
per-surface mirror rendered from a **tag** of this repository by Hatsu/Nen, with a drift check
([`handbooks/README.md` → *How canon reaches a consumer*](handbooks/README.md#how-canon-reaches-a-consumer-con-13)).

## Working here

- [`AGENTS.md`](AGENTS.md) is the contract for any agent (and human) editing canon here;
  [`.claude/rules/`](.claude/rules/) holds the depth. Every change is a PR the human merges (G4).
- Hatsu-adopted (`hatsu:tenkai`): [`nen/contract.json`](nen/contract.json) declares the one `canon`
  lane (`lint` = [`scripts/canon_check.sh`](scripts/canon_check.sh), `release` = the rendered
  publisher) and [`nen/workflow.json`](nen/workflow.json) the policy every Hatsu phase reads, so
  `hatsu:build`, `aka`, `mukai` and `en` drive a PR here to its G4 merge prompt.
- Rule ids are append-only and stable; `handbooks/VERSION` bumps with every change to the canon a
  consumer mirrors (`AGENTS.md` § 2 rule 3) — a machinery-only change leaves it where it is.
- Publishing a release here notifies the public Bankai site:
  [`.github/workflows/notify-site.yml`](.github/workflows/notify-site.yml) sends one
  `source-released` dispatch to `zheref/bankai-site`, whose sources refresh then starts at once
  instead of at its daily poll. It never sends for a draft or a prerelease, and a prerelease promoted
  later to a full release is not notified either (promotion fires `released`, not `published`; the
  site's daily poll picks it up). `scripts/canon_check.sh workflows`, a CI job of `canon.yml`, holds
  its trigger, guard, token and target by name, each of its four steps by sha256
  (`NOTIFY_STEP_SHA256`), and the whole file by sha256 (`NOTIFY_WF_SHA256`, the outer pin, which alone
  holds comments, the workflow's name, the concurrency group, `runs-on` and the timeout). A
  reviewed edit of the workflow updates the file digest, and the step digest of any step it
  changes, in `scripts/canon_check.sh` in the same pull request. The maintainer provisions it (ruling R-2026-11-17-03); until
  then a published release fails that run, saying the site was not notified, and the release itself
  is never touched:
  1. create the Jiraiya GitHub App with Contents read and write only;
  2. install it on `zheref/bankai-site` only;
  3. add this repository's secrets `JIRAIYA_APP_ID` and `JIRAIYA_APP_PRIVATE_KEY`;
  4. set the site's variable `SOURCE_RELEASE_ACTOR` to the App's `<app-slug>[bot]` login;
  5. re-run the last red `notify-site` run, or publish the next release, and confirm one
     `repository_dispatch` run of the site's sources refresh.

  **This is the first credential this repository has ever held.** This workflow gives the
  repository a credential that can write to the site repository's contents. Anyone who can run a
  workflow with that secret can write there, and a repository secret is readable by any workflow
  run here, not only by this release workflow. Hardening options are put to the maintainer on
  BH-PR-#32: keep the two secrets in a GitHub Environment restricted to release tags, and protect
  the receiving repository's default branch against direct writes by the App.
- This repository is public by design and **names no private repository** —
  [`docs/PUBLIC-REDACTION.md`](docs/PUBLIC-REDACTION.md).
- Where everything came from, what was renamed, reconciled and left behind:
  [`MIGRATION.md`](MIGRATION.md).
- License: [MIT](LICENSE), matching the rest of the estate.
