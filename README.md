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

## Using Handbooks with Hatsu and Nen 1.x

The [handbook set](handbooks/VERSION) has its own version. A Hatsu or Nen
upgrade leaves your mirrored rules at their current tag. To adopt Handbooks
v0.13.0, wait for its [release](https://github.com/zheref/bankai-handbooks/releases),
then run `hatsu:limbo to v0.13.0 as sync` in the consumer repository. Review
the generated changes on each surface. Use `hatsu:kido` to record a port ruling.

For work in this repository, the [Nen contract](nen/contract.json) accepts
Nen 1.0.0 and later 1.x versions. A fresh install uses the exact release in
`dependency.pinned_ref`. In 1.x, existing commands, required output fields
and documented exit codes stay compatible. New optional fields may appear.

An older 1.x binary can meet the minimum and still be behind the pin.
For example, with a v1.1.0 pin, Nen 1.0.0 can lint this repository, but
`nen shu tools --repo .` reports `BEHIND` and exits 7. Follow the
`install_paths.nen_present_out_of_range` commands in the contract to fetch
the pinned bootstrap to a file. Check its SHA-256 against
`dependency.bootstrap.scriptSha256` before running it. Link the returned
executable as `nen` in a session-local directory at the front of your PATH,
then rerun the checks.

If your project still uses Nen 0.x, follow the
[Hatsu upgrade guide](https://github.com/zheref/hatsu/blob/main/docs/UPGRADING-TO-1.md).
First add the gates schema on the old pin. After that change merges, update
the other schemas, pin and checksums together. Check the selected binary
and the repository configuration from the checkout root.

```sh
nen --version
nen shu tools --repo .
nen schema check --repo .
nen shu lint --repo .
```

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
  its trigger, guard, environment, token and target by name; refuses any byte outside printable
  ASCII, tab and LF (so no CR or NEL line break can hide a key from the line checks); freezes the
  job header (`NOTIFY_JOB_HEADER_SHA256`) and each of its four steps (`NOTIFY_STEP_SHA256`) by
  sha256; and pins the whole file by sha256 (`NOTIFY_WF_SHA256`, the outer pin, which alone
  holds comments, the workflow's name, the concurrency group, `runs-on` and the timeout). A
  reviewed edit of the workflow updates the file digest, and the header or step digest of any
  block it changes, in `scripts/canon_check.sh` in the same pull request.

  **Where the credential lives (the maintainer's ruling of 2026-12-04 on BH-PR-#32).** The two
  secrets live in this repository's GitHub Environment `bankai-site-notify`, which the maintainer
  restricts to `v*` tags, and never among the repository secrets. The `notify` job names that
  environment, and `canon_check.sh workflows` refuses any other form of that line. The restriction
  and the place of the secrets are repository settings: no file here can set or check them. This is
  the first credential this repository has ever held: the App can write the site repository's
  contents. An environment secret is handed only to a job that names the environment on a ref the
  environment admits, so with the `v*` rule in place a workflow run on a branch or a pull request
  cannot read the key.

  The maintainer's part (ruling R-2026-11-17-03), in this order. Until it is done, each published
  release fails that run, saying the site was not notified, and the release itself is never touched:
  1. Create the Jiraiya GitHub App with Contents read and write only, and install it on
     `zheref/bankai-site` only.
  2. Create the Environment `bankai-site-notify` here (Settings, Environments) before publishing the
     next release. Set its deployment branches and tags to selected ones, with one tag rule, `v*`,
     and no branch rule. GitHub creates a missing environment by itself the first time a job names
     it, with no restriction at all, so an environment left to that default restricts nothing.
  3. Add `JIRAIYA_APP_ID` and `JIRAIYA_APP_PRIVATE_KEY` as secrets of that environment, NOT as
     repository secrets: a repository secret of the same name is handed to every workflow run here,
     and no workflow file or check can see which of the two a run was given, so a green run proves
     only that they are set. What settles it: `gh api repos/zheref/bankai-handbooks/actions/secrets
     --jq '.secrets[].name'` lists no `JIRAIYA_*` name.
  4. Set the site's variable `SOURCE_RELEASE_ACTOR` to the App's `<app-slug>[bot]` login.
  5. Publish the next release (or re-run the last red `notify-site` run) and confirm one
     `repository_dispatch` run of the site's sources refresh.

  What the environment changes for a release: its tag must match `v*`, as every tag of this
  repository does today (`v0.6.0`, `v0.11.0`, `v0.12.0`, read 2026-12-04). A release published on any
  other tag is not admitted by the environment, so no step runs and the run carries no `Bankai site
  not notified` message. Each run on an admitted tag is also recorded as a deployment to
  `bankai-site-notify`. Two things GitHub's current documentation does not state, which the first
  release will show: that a job on a tag outside the rule fails rather than waits, and that the
  deployment record needs no `GITHUB_TOKEN` permission under `permissions: {}`.

  What is left after it. The key is handed to any workflow run on a `v*` tag that names the
  environment, whatever commit the tag points at. This repository's one tag ruleset, "tags: v*
  immutable" on `refs/tags/v*` (read 2026-12-04), refuses updating, deleting and force-moving such a
  tag, with no bypass, but it has no creation rule: anyone who can push here can create a new `v*`
  tag on any commit, an unmerged one carrying another workflow included, and no pull-request check
  sees that. A required reviewer on the environment would not close it for this personal
  repository, because the owner's credentials can approve it. What bounds a leaked token is on the
  receiving side, protecting that repository's default branch against direct writes by the App,
  which is the maintainer's to set there.

  The Hatsu sender (HA-PR-#644) names the same environment the same way; the nen sender
  (NN-PR-#714) does not name it and still reads repository secrets.
- This repository is public by design and **names no private repository** —
  [`docs/PUBLIC-REDACTION.md`](docs/PUBLIC-REDACTION.md).
- Where everything came from, what was renamed, reconciled and left behind:
  [`MIGRATION.md`](MIGRATION.md).
- License: [MIT](LICENSE), matching the rest of the estate.
