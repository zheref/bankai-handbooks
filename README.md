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
- This repository is public by design and **names no private repository** —
  [`docs/PUBLIC-REDACTION.md`](docs/PUBLIC-REDACTION.md).
- Where everything came from, what was renamed, reconciled and left behind:
  [`MIGRATION.md`](MIGRATION.md).
- License: [MIT](LICENSE), matching the rest of the estate.
