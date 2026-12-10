#!/usr/bin/env bash
# canon_check.sh — the mechanical verification of a public canon repository.
#
# There is no build here: the product is prose. What can go silently wrong is
# (1) a private name reaching the public tree, (2) a relative link that does not
# resolve, and (3) a nen/ declaration that does not parse. This script is the
# `lint` verb of the `canon` lane (nen/contract.json), the one iteration check
# nen/workflow.json declares, and the body of every job in
# .github/workflows/canon.yml -- one implementation, run locally by nen shu lint
# and in CI per job.
#
# USAGE
#   scripts/canon_check.sh [all | redaction | links | taxonomy | workflows]   (default: all)
#   scripts/canon_check.sh --self-test
#
# WHAT IS SCANNED: the COMMITTABLE set, `git ls-files --cached --others
# --exclude-standard` -- every tracked file plus every untracked file .gitignore
# does not exclude. So a draft not yet added is scanned, a generated tree
# (.nen/, Reports/, .claude/worktrees/) is not, and a file forced past
# .gitignore with `git add -f` is scanned wherever it sits: there is no
# directory-name exclusion to hide in. The local run (drafts included) scans a
# superset of CI's tracked set, so a local pass implies the CI pass. A relative
# link resolves only against that set: a target that exists on this machine
# but is ignored or untracked is dangling for every other checkout.
#
# HOW A MATCH IS JUDGED. Every detector prints `path:line:match` (grep -o); the
# allow-list is applied to the MATCH FIELD ALONE and anchored to the whole slug,
# so an admitted slug followed by more slug characters is not admitted, and a
# path or URL fragment that merely contains an admitted token hides nothing.
# grep runs with -a: a binary file is scanned as text rather than reported on
# stderr and skipped. A grep exit of 2 (a file it could not read) is itself a
# finding: an unread file is not a clean one.
#
# EXIT  0 every selected check clean · 1 a finding, printed · 2 usage, or nen
# absent for `taxonomy` with no finding (a finding always outranks the missing
# tool). A finding is printed as a GitHub Actions annotation when GITHUB_ACTIONS
# is set and as a plain line otherwise.
#
# The redaction patterns are SHAPE-based on purpose: this repository must never
# spell a private name in order to find one (docs/PUBLIC-REDACTION.md). The one
# github.com URL admitted outside the four public repositories is the fictional
# fixture the rendered scripts/release-publish.sh carries in a comment (the
# legend's Acme family, owner `acme`, repository `widget`) -- that exact URL and
# nothing wider.
set -uo pipefail

usage() { echo "usage: scripts/canon_check.sh [all | redaction | links | taxonomy | workflows] | --self-test" >&2; exit 2; }
[ "$#" -le 1 ] || usage
what="${1:-all}"

if [ "$what" = "--self-test" ]; then
  SELF_TEST=1
else
  here="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
  cd "$here" || exit 2
fi
fail=0
tool_missing=0

say() { # level, message
  if [ -n "${GITHUB_ACTIONS:-}" ]; then printf '::%s::%s\n' "$1" "$2"; else printf '%s: %s\n' "$1" "$2"; fi
}

load_files() {
  # The committable set. A tracked file deleted without `git rm` is still listed
  # and would read as unreadable; it is skipped here and named once, since a
  # missing file carries nothing to leak.
  FILES=()
  while IFS= read -r -d '' f; do
    if [ -e "$f" ]; then FILES+=("$f"); else say notice "skipped: $f is tracked but absent from the working copy (git rm it)"; fi
  done < <(git ls-files -z --cached --others --exclude-standard)
}

scan() { # pattern, grep flags (-i or empty) -> "path<TAB>line:match" lines; grep's own exit code (1 = no match)
  # --null ends the path with NUL (the long spelling: BSD grep's -Z means
  # decompress), so a path that itself carries ':' cannot forge the line-number
  # or match field; the NUL becomes a TAB for the text tools after it.
  # -i where the caller says so: a host or an owner is case-insensitive on GitHub.
  [ "${#FILES[@]}" -gt 0 ] || return 1
  grep -naoHE --null ${2:-} "$1" -- "${FILES[@]}" | tr '\0' '\t'
  return "${PIPESTATUS[0]}"
}

check() { # title, detector (ERE), allow-list (ERE over the lower-cased match field, whole-slug anchored; empty = admit nothing), grep flags
  local out rc
  out=$(scan "$2" "${4:-}"); rc=$?
  if [ "$rc" -ge 2 ]; then
    say error "a file could not be read (grep exited $rc while scanning for: $1) -- an unread file is not a clean one; the matches in the readable files follow"
    fail=1
  fi
  if [ -n "$3" ]; then
    out=$(printf '%s\n' "$out" | awk -F'\t' -v re="$3" 'NF == 0 { next } { m = $2; sub(/^[0-9]+:/, "", m); if (tolower(m) !~ re) print }'); rc=$?
    if [ "$rc" -ne 0 ]; then say error "$1: the allow-list filter failed (awk exited $rc); nothing was admitted"; fail=1; return; fi
  fi
  if [ -n "$out" ]; then
    say error "$1"
    printf '%s\n' "$out" | tr '\t' ':' | head -40
    fail=1
  fi
}

redaction() {
  # Every detector takes the WHOLE slug -- every character a GitHub repository name
  # may carry after the prefix, `.` included, so a dotted tail is part of the slug --
  # and the anchored allow-list sees an admitted slug with a longer tail whole and
  # refuses it. Admitted after an admitted name: `.git` (a clone URL, as the other
  # two detectors admit), a plain file extension (`.md`, `.json`, `.yml`, `.yaml`,
  # `.sh`, `.txt`, so `bankai-handbooks.md` and the `.bankai-session.json` dotfile
  # pass), and then one full stop or an ellipsis; any other dotted word after the
  # name is a slug and is refused. A URL is taken as
  # host/owner/repo only, so two URLs side by side in a JSON array or a table cell
  # are two matches, never one.
  # Lower-case only, on purpose: a repository slug is lower-case, while `Bankai-Agent:`,
  # `Bankai-Run:` (trailer keys), `Bankai-owned` (prose) and `BANKAI-AGENTS-ROSTER` (a
  # document title) are system names the policy keeps (docs/PUBLIC-REDACTION.md,
  # "What is deliberately not redacted").
  # The public repositories are zheref/hatsu, zheref/nen, this one, and the public
  # Bankai site, zheref/bankai-site, admitted for the release notifier
  # (.github/workflows/notify-site.yml, zheref/bankai-handbooks#25). As with the
  # other public names, the bare name `bankai-site` passes anywhere, so a prose
  # `<other-owner>/bankai-site` (no URL) is not refused; the owner slug and the
  # github.com URL pass only under zheref, so a URL under another owner is refused.
  # `rule` (`bankai-rule`) remains admitted solely for dated changelog records after HR-394 renamed it to `hatsu:kido`.
  # `site-notify` (`bankai-site-notify`) is the name of the GitHub Environment the notifier's job names (the
  # maintainer's ruling of 2026-12-04 on BH-PR-#32), not a repository; admitted as that one name, under the same tail rule as the other admitted names.
  check "a bankai-<x> slug that is not this repo, a stack id or a skill/historical slug" \
    '\bbankai-[a-z0-9_.-]+' \
    '^bankai-(handbooks|machinery|quality|mode|rule|session|site|site-notify)(\\.(git|md|json|ya?ml|sh|txt))?(\\.|\\.\\.\\.)?$'
  check "an owner slug outside the four public repositories" \
    'zheref/[A-Za-z0-9_.-]+' \
    '^zheref/(hatsu|nen|bankai-handbooks|bankai-site)(\\.git)?\\.?$' \
    -i
  # The detector requires an ASCII alphanumeric after the slash, so an ELIDED url
  # (github.com/<ellipsis>) used in prose examples is never a match to begin with.
  check "a github.com link outside the four public repos (the one admitted fixture is the publisher's fictional acme widget)" \
    'github\.com/[A-Za-z0-9][A-Za-z0-9_.-]*(/[A-Za-z0-9_.-]+)?' \
    '^github\\.com/(zheref/(hatsu|nen|bankai-handbooks|bankai-site)(\\.git)?\\.?|acme/widget\\.git)$' \
    -i
  # A URL is admitted on its owner/repo alone, so a path that walks back out of an
  # admitted repository (`/..`) is refused outright: it resolves somewhere else.
  check "a github.com URL walking back out of its repository with /.." \
    'github\.com/[^ )>"'"'"'|]*/\.\.' \
    '' \
    -i
  check "a LINKED placeholder object id (they stay unlinked)" \
    '\[(RR|RS|RA|RB|RC|RD)-(IS|PR)-#[0-9]+\]\(' \
    ''
}

links() {
  local hits rc
  hits=$(scan '\]\([^)#][^)]*\)'); rc=$?
  if [ "$rc" -ge 2 ]; then say error "links: grep exited $rc -- a file could not be read"; fail=1; return; fi
  hits=$(printf '%s\n' "$hits" | awk -F'\t' 'NF == 2 && $1 ~ /\.md$/ { m = $2; sub(/^[0-9]+:\]\(/, "", m); sub(/\)$/, "", m); if (m !~ /^https?:\/\//) print $1 "\t" m }')
  while IFS= read -r hit; do
    [ -n "$hit" ] || continue
    src="${hit%%	*}"; target="${hit#*	}"
    case "$src" in */*) base="${src%/*}";; *) base=".";; esac
    path="${target%%#*}"
    [ -z "$path" ] && continue
    # A target carrying a placeholder is documentation, not a path.
    case "$path" in
      http*|mailto:*) continue;;
      *'{'*|*'}'*|*'<'*|*'>'*) continue;;
    esac
    if ! committable "$(normalize "$base/$path")"; then
      say "error file=$src" "dangling relative link -> $path"
      fail=1
    fi
  done <<< "$hits"
}

normalize() { # a/./b/../c -> a/c, never leaving the repository root
  local in="$1" out="" seg
  local IFS='/'
  for seg in $in; do
    case "$seg" in
      ''|.) ;;
      ..) if [ "$out" = "${out%/*}" ]; then out=""; else out="${out%/*}"; fi ;;
      *) out="${out:+$out/}$seg" ;;
    esac
  done
  printf '%s' "$out"
}

committable() { # path -> 0 when it is a committable file, or a directory holding one
  # A link that resolves only on this machine (an ignored file, a stray draft the
  # reader will not have) is dangling for every other checkout: the target has to
  # be in the committable set, as a file or as the directory of one.
  local p="$1"
  [ -n "$p" ] || return 0
  # A short-circuiting grep closed the pipe before printf finished on large
  # inventories. With pipefail that SIGPIPE appeared as a missing link (#37).
  local file
  for file in "${FILES[@]}"; do
    if [[ "$file" == "$p" || "$file" == "$p/"* ]]; then return 0; fi
  done
  return 1
}

taxonomy() {
  if ! command -v nen >/dev/null 2>&1; then
    say error "taxonomy: nen is not on PATH; bootstrap it at nen/contract.json's dependency.pinned_ref first"
    tool_missing=1
    return
  fi
  nen schema check --repo "$PWD" || fail=1
}

# ---- workflows: the release notifier's invariants, by name (zheref/bankai-handbooks#25) ----
# .github/workflows/notify-site.yml holds this repository's only credential. Every
# property its acceptance criteria rest on is checked here, each with its own
# message, so dropping a guard or widening the token is a red CI job rather than
# something only a reader would notice (QA-17, QA-18; Phinks P-B1, Nobunaga N1).
# Shape-based, like the rest of this script: exact lines, no YAML parser.
NOTIFY_WF=".github/workflows/notify-site.yml"
NOTIFY_GUARD="    if: \${{ github.repository == 'zheref/bankai-handbooks' && github.event.release.draft == false && github.event.release.prerelease == false }}"
NOTIFY_TARGET="repos/zheref/bankai-site/dispatches"
NOTIFY_REPORTER_IF="        if: \${{ failure() && steps.token.outcome == 'failure' }}"
NOTIFY_ROOT_KEYS="name on permissions concurrency jobs"
NOTIFY_JOB_KEYS="if runs-on environment timeout-minutes steps"
# The environment the job names (the maintainer's ruling of 2026-12-04 on
# BH-PR-#32): its two secrets live there, never among the repository secrets.
# The line is held exactly as written: one plain line, not quoted, tagged,
# anchored, an expression or the mapping form. The maintainer's restriction of
# that environment to v* tags is a repository setting that no file can check.
NOTIFY_ENV_LINE="    environment: bankai-site-notify"
# The four steps, in order, each frozen as a block by sha256 (its comment lines and
# trailing blank lines dropped): env:, shell:, if: placement, the pinned action,
# with: and the run: script are all inside it, so a GH_HOST, a moved if:, a curl
# beside the gh api call or a neutered credential check changes a digest (Nobunaga
# R2-W1, R2-W3). The named checks above them say WHICH property moved; a reviewed
# edit of a step updates its digest here, in the same pull request, which a human
# reviews: canon.yml runs the pull request's own copy of this script.
NOTIFY_STEPS="Require the Jiraiya App credential
Mint a token for zheref/bankai-site only
Send source-released to zheref/bankai-site
Say the site was not notified when the token was refused"
# THE OUTER PIN: the whole workflow file by sha256, checked last (as Hatsu's
# validator pins RELEASE_WORKFLOW_SHA256). The named checks and the step digests
# above it say WHICH property moved; this pin refuses every other edit, whatever
# its spelling. It alone holds: comments; the workflow's name; the concurrency
# group's text and cancel-in-progress; the runs-on value and the timeout's value;
# and any YAML spelling these line checks do not read (Copilot on BH-PR-#32,
# round 2: a quoted flow-style job). A reviewed edit of the workflow therefore
# updates NOTIFY_WF_SHA256 here, and NOTIFY_STEP_SHA256 too when a step changed,
# in the same pull request, which a human reviews: canon.yml runs the pull
# request's own copy of this script.
# The job's header, from `  notify:` to `    steps:`, frozen as a block by sha256
# like each step (comment lines and trailing blank lines dropped; the outer pin
# still holds the comments): a YAML continuation line under the environment line
# (`      production`), which the line checks read as a separate line but a parser
# folds into the environment's value, changes it (Feitan F1, round 9).
NOTIFY_JOB_HEADER_SHA256="e27174961881b0b4aafb927356dbd4dbd8980aa7ab56633013506725f29dbf2f"
NOTIFY_WF_SHA256="68086cc94fb63d2c5784544a8a5450db5b35211caae2c5d13d5b329221215fc6"
NOTIFY_STEP_SHA256="e35f1abb47542b2c8280e9e37ecf206fbaa25832c82bfd0bb455281eee59a233
1ea633db62c1428c469627dea7a77a87b409df1b7696ff8bd18f59a33da47aa2
71961a4e0ba69bbf2803fe47519e177b9a8dc7b17738321921c3614094ea6e38
17dcd88fa31d3073313a35c008e7c225a33186950b8d8d8a29909422feea5c19"
sha256_of() { if command -v sha256sum >/dev/null 2>&1; then sha256sum | cut -d' ' -f1; else shasum -a 256 | cut -d' ' -f1; fi; }
# The job's header block, from `  notify:` to `    steps:`, comment lines dropped.
notify_job_header() { # file
  awk '/^  notify:[[:space:]]*$/ { on = 1 } on && !/^[[:space:]]*#/ { print } on && /^    steps:/ { exit }' "$1"
}
# One step's block, from its `- name:` line to the next step or a shallower key.
notify_step_block() { # name, file
  awk -v want="      - name: $1" '
    $0 == want { on = 1; print; next }
    on && (/^      - / || /^[^ ]/ || /^ [^ ]/ || /^  [^ ]/ || /^   [^ ]/ || /^    [^ ]/ || /^     [^ ]/) { exit }
    on && !/^[[:space:]]*#/ { buf = buf $0 "\n"; if ($0 ~ /[^[:space:]]/) { printf "%s", buf; buf = "" } }
  ' "$2"
}
workflows() {
  local f="$NOTIFY_WF" got
  wf_fail() { say error "workflows: $f: $1"; fail=1; }
  if [ ! -f "$f" ]; then wf_fail "missing (the release notifier is required here)"; return; fi
  # Plain ASCII only: every check below reads the file line by line on LF, while
  # YAML also breaks lines on a lone CR (and libyaml on NEL, U+0085; LS and PS
  # are line breaks in YAML 1.1 too), so a CR or NEL hidden in a comment could
  # carry a key no line check sees. Any byte outside printable ASCII, tab and LF
  # is refused by name (Feitan F2, round 9); a UTF-8 BOM is too.
  LC_ALL=C grep -q "$(printf '[^\t -~]')" "$f" \
    && wf_fail "the workflow file must be plain ASCII (printable characters, tab and LF only): a CR, NEL, LS, PS, BOM or any other byte YAML may read as a line break or the line checks cannot see is refused"
  # The trigger: `release: types: [published]` and nothing else under `on:`.
  got=$(awk '/^on:[[:space:]]*$/ { inon = 1; next } /^[^[:space:]#]/ { inon = 0 } inon && !/^[[:space:]]*(#|$)/' "$f")
  [ "$got" = "$(printf '  release:\n    types: [published]')" ] || wf_fail "the trigger must be exactly release: types: [published]"
  # No GITHUB_TOKEN permission, at workflow or job level.
  [ "$(grep -c '^permissions:' "$f")" = 1 ] && grep -qx 'permissions: {}' "$f" || wf_fail "the workflow must declare permissions: {} and nothing wider"
  grep -qE '^[[:space:]]+permissions:' "$f" && wf_fail "no job or step may declare permissions"
  # One job, `notify`.
  got=$(awk '/^jobs:[[:space:]]*$/ { injobs = 1; next } /^[^[:space:]#]/ { injobs = 0 } injobs && /^  [A-Za-z0-9_-]+:/ { sub(/:.*/, ""); sub(/^  /, ""); print }' "$f")
  [ "$got" = "notify" ] || wf_fail "the workflow must have exactly one job, notify"
  # Every jobs-level entry, whatever its spelling (a quoted key, a flow mapping, a
  # key with an inline value, a merge key, a complex key): any line under `jobs:`
  # indented less than a job's own keys must be exactly `  notify:`.
  grep -qx 'jobs:' "$f" || wf_fail "the jobs: line must be exactly 'jobs:' (no inline value)"
  got=$(awk '/^jobs:/ { on = 1; next } on && /^[^[:space:]#]/ { exit } on && !/^[[:space:]]*(#|$)/ { match($0, /^[ \t]*/); if (RLENGTH < 4) print }' "$f")
  [ "$got" = "  notify:" ] || wf_fail "every entry under jobs: other than exactly '  notify:' is refused, whatever its spelling (quoted, flow, inline, <<:, ?)"
  # One YAML document, read as written: a second document after `---`, or an
  # anchor, alias or tag, would let YAML mean something these line checks do not
  # see (orchestrator's extra pass, E-1).
  grep -qE '^(---|\.\.\.)([[:space:]]|$)' "$f" && wf_fail "the workflow must be one YAML document (no --- or ... marker)"
  grep -qE '(^|[[:space:]])(-|[^[:space:]#]+:)[[:space:]]+[&*!]' "$f" \
    && wf_fail "YAML anchors, aliases and tags (&name, *name, !tag) are refused: these checks read the file as written"
  # Only these top-level keys, whatever their spelling (a quoted "env": too): every
  # line that starts a top-level entry is read up to its first colon.
  got=$(grep -E '^[^[:space:]#]' "$f" | sed 's/:.*//' | sort | tr '\n' ' ')
  [ "$got" = "$(printf '%s\n' $NOTIFY_ROOT_KEYS | sort | tr '\n' ' ')" ] || wf_fail "the top-level keys must be exactly: $NOTIFY_ROOT_KEYS (no env:, no defaults:)"
  # The wake condition, where it must sit: the first line of the notify job, exactly.
  got=$(awk '/^  notify:[[:space:]]*$/ { on = 1; next } on && !/^[[:space:]]*(#|$)/ { print; exit }' "$f")
  [ "$got" = "$NOTIFY_GUARD" ] && [ "$(grep -cE '^[[:space:]]+if:' "$f")" = 2 ] \
    || wf_fail "the notify job's if: must be exactly the release guard (repository, not draft, not prerelease), as the job's first line, and only the reporter step may carry another"
  # Only these job keys: an env: or defaults: on the job would reach every step,
  # its GH_HOST included, without changing a step's digest (Copilot on BH-PR-#32).
  got=$(awk '/^  notify:[[:space:]]*$/ { on = 1; next } on && /^  [^ ]/ { exit } on && /^[^ ]/ { exit } on && /^    [^[:space:]#]/ { sub(/^    /, ""); sub(/:.*/, ""); print }' "$f" | sort | tr '\n' ' ')
  [ "$got" = "$(printf '%s\n' $NOTIFY_JOB_KEYS | sort | tr '\n' ' ')" ] || wf_fail "the notify job's keys must be exactly: $NOTIFY_JOB_KEYS (no env:, no defaults:, nothing a step would inherit)"
  # The environment line, exactly as written, and only one of it.
  got=$(grep -E "^[[:space:]]*[\"']?environment[\"']?[[:space:]]*:" "$f")
  [ "$got" = "$NOTIFY_ENV_LINE" ] || wf_fail "the notify job's environment must be exactly the one line '$NOTIFY_ENV_LINE' as written (not absent, another name, an expression, quoted, tagged, anchored or the mapping form)"
  # The steps, in order; every item of the step list is one of them, so an
  # unnamed `- run:` or `- uses:` step cannot sit outside every step digest.
  got=$(grep -E '^      - name: ' "$f" | sed 's/^      - name: //')
  [ "$got" = "$NOTIFY_STEPS" ] || wf_fail "the steps must be exactly, in order: $(printf '%s' "$NOTIFY_STEPS" | tr '\n' '/' )"
  # EVERY block-sequence item counts, whatever follows the dash: a flow mapping
  # (`- {run: x}`), a quoted key (`- "run": x`) or a bare dash (E-1).
  [ "$(grep -cE '^[[:space:]]*-([[:space:]]|$)' "$f")" = "$(grep -cE '^      - name: ' "$f")" ] \
    || wf_fail "every list item must be one of the four named steps (an unnamed or extra step, or a list item anywhere else, is refused)"
  while IFS= read -r step; do
    case "$step" in
      "Say the site was not notified when the token was refused")
        notify_step_block "$step" "$f" | grep -qxF "$NOTIFY_REPORTER_IF" \
          || wf_fail "the reporter step must carry exactly its if: (failure() && the token step failed)" ;;
      *) notify_step_block "$step" "$f" | grep -qE '^[[:space:]]+if:' \
          && wf_fail "the step \"$step\" must carry no if: (only the reporter may)" ;;
    esac
  done <<EOF
$NOTIFY_STEPS
EOF
  grep -qE 'continue-on-error' "$f" && wf_fail "no job or step may declare continue-on-error"
  # Every action pinned to a full commit sha.
  grep -E '^[[:space:]]*(- )?uses:' "$f" | grep -qvE 'uses: [A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+@[0-9a-f]{40}( #.*)?$' \
    && wf_fail "every uses: must pin a full 40-character commit sha"
  # The token: owner zheref, the site repository alone, contents write alone, revoked.
  [ "$(grep -cE '^[[:space:]]+owner:' "$f")" = 1 ] && grep -qx '          owner: zheref' "$f" || wf_fail "the mint step's owner must be the exact line '          owner: zheref' (indentation included)"
  [ "$(grep -cE '^[[:space:]]+repositories:' "$f")" = 1 ] && grep -qx '          repositories: bankai-site' "$f" || wf_fail "the mint step's repositories must be the exact line '          repositories: bankai-site' (indentation included)"
  { [ "$(grep -cE '^[[:space:]]+permission-[a-z-]+:' "$f")" = 1 ] && grep -qx '          permission-contents: write' "$f"; } \
    || wf_fail "the mint step must ask for permission-contents: write and nothing else (the exact line '          permission-contents: write', indentation included)"
  grep -q 'skip-token-revoke' "$f" && wf_fail "the token must be revoked at job end (no skip-token-revoke)"
  # One send, to the site.
  [ "$(grep -oE '\bgh[[:space:]]+api\b' "$f" | wc -l | tr -d ' ')" = 1 ] || wf_fail "the workflow must make exactly one gh api call"
  got=$(grep -oE 'repos/[^[:space:]"'"'"']+/dispatches' "$f" | sort -u)
  [ "$got" = "$NOTIFY_TARGET" ] || wf_fail "the dispatch target must be exactly $NOTIFY_TARGET"
  # No expression in a run body: Actions substitutes it into the shell source.
  got=$(awk '
    function indent(s) { match(s, /^ */); return RLENGTH }
    inrun && NF && indent($0) <= runind { inrun = 0 }
    inrun && /\$\{\{/ { print NR; next }
    /^[[:space:]]*(- )?run:[[:space:]]*([|>].*)?$/ { inrun = 1; runind = indent($0); next }
    /^[[:space:]]*(- )?run:[[:space:]]*[^|>[:space:]]/ && /\$\{\{/ { print NR }
  ' "$f")
  [ -z "$got" ] || wf_fail "a run: body carries a \${{ }} expression (line $got); pass the value through env:"
  # The job header frozen as a block (NOTIFY_JOB_HEADER_SHA256).
  have=$(notify_job_header "$f" | sha256_of)
  [ "$have" = "$NOTIFY_JOB_HEADER_SHA256" ] || wf_fail "the notify job's header (from '  notify:' to '    steps:') has changed from its reviewed form (sha256 $have); a reviewed edit updates NOTIFY_JOB_HEADER_SHA256 in scripts/canon_check.sh"
  # Each step frozen as a block (NOTIFY_STEP_SHA256): the last word on any edit.
  local i=0 want have
  while IFS= read -r step; do
    i=$((i + 1))
    want=$(printf '%s\n' "$NOTIFY_STEP_SHA256" | sed -n "${i}p")
    have=$(notify_step_block "$step" "$f" | sha256_of)
    [ "$have" = "$want" ] || wf_fail "the step \"$step\" has changed from its reviewed form (sha256 $have); a reviewed edit updates NOTIFY_STEP_SHA256 in scripts/canon_check.sh"
  done <<EOF
$NOTIFY_STEPS
EOF
  # The outer pin, last: any edit the named checks did not catch.
  have=$(sha256_of < "$f")
  [ "$have" = "$NOTIFY_WF_SHA256" ] || wf_fail "the workflow file has changed from its reviewed form (sha256 $have); a reviewed edit updates NOTIFY_WF_SHA256 (and NOTIFY_STEP_SHA256 when a step changed) in scripts/canon_check.sh in the same pull request"
}

run() { # the selected checks over the committable set; returns the exit code
  load_files
  case "$what" in
    all) redaction; links; taxonomy; workflows ;;
    redaction) redaction ;;
    links) links ;;
    taxonomy) taxonomy ;;
    workflows) workflows ;;
    *) usage ;;
  esac
  if [ "$fail" -ne 0 ]; then return 1; fi
  if [ "$tool_missing" -ne 0 ]; then return 2; fi
  if [ "$what" = workflows ]; then echo "canon_check: workflows clean ($NOTIFY_WF)"; return 0; fi
  echo "canon_check: $what clean (${#FILES[@]} committable files)"
  return 0
}

# ---- self-test: every guard has a negative test (QA-18, QA-16) ----------------
self_test() {
  local me pass=0 total=0
  me="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/$(basename "${BASH_SOURCE[0]}")"
  tmp="$(mktemp -d)" && [ -d "$tmp" ] || { echo "canon_check --self-test: mktemp failed" >&2; exit 2; }
  trap 'rm -rf "$tmp"' EXIT

  mk() { # name -> a fresh git repository carrying a copy of this script, cwd there
    local d="$tmp/$1"
    mkdir -p "$d/scripts" "$d/docs"
    cp "$me" "$d/scripts/canon_check.sh"
    printf '.nen/\nReports/\n' > "$d/.gitignore"
    printf '# policy\n' > "$d/docs/PUBLIC-REDACTION.md"
    printf '# ok\n[policy](docs/PUBLIC-REDACTION.md)\n' > "$d/README.md"
    git -C "$d" init -q
    git -C "$d" add -A >/dev/null
    printf '%s' "$d"
  }
  expect() { # label, want-exit, repo, args...
    local label="$1" want="$2" d="$3"; shift 3
    local got
    ( cd "$d" && bash scripts/canon_check.sh "$@" >/dev/null 2>&1 ); got=$?
    total=$((total + 1))
    if [ "$got" = "$want" ]; then pass=$((pass + 1)); printf '  ok    %s (exit %s)\n' "$label" "$got"
    else printf '  FAIL  %s: wanted exit %s, got %s\n' "$label" "$want" "$got"; fi
  }
  expect_msg() { # label, want-exit, pattern the output must contain, repo, args...
    local label="$1" want="$2" pat="$3" d="$4"; shift 4
    local got out
    out=$( cd "$d" && bash scripts/canon_check.sh "$@" 2>&1 ); got=$?
    total=$((total + 1))
    if [ "$got" = "$want" ] && printf '%s\n' "$out" | grep -qF -- "$pat"; then pass=$((pass + 1)); printf '  ok    %s (exit %s, named)\n' "$label" "$got"
    else printf '  FAIL  %s: wanted exit %s naming "%s", got %s\n' "$label" "$want" "$pat" "$got"; fi
  }
  # The private shapes below are placeholders, never a real name
  # (docs/PUBLIC-REDACTION.md), and every probe is spelled as two adjacent
  # string literals so this script's own text never carries the shape it hunts.
  local priv="zheref""/PLACEHOLDER-private"
  local d

  d=$(mk clean);                                                      expect "clean tree is clean" 0 "$d" redaction
  expect "clean tree's links resolve" 0 "$d" links
  d=$(mk priv);   printf 'see %s\n' "$priv" > "$d/a.md";             expect "a private owner slug is refused" 1 "$d" redaction
  d=$(mk pfx);    printf '%s\n' "zheref""/hatsu-extra" > "$d/a.md";          expect "an admitted slug with more characters is refused" 1 "$d" redaction
  d=$(mk dot);    printf '%s\n' "zheref""/nen." > "$d/a.md";                  expect "an admitted slug before a full stop is admitted" 0 "$d" redaction
  d=$(mk bank);   printf '%s\n' "bankai-""sessionx" > "$d/a.md";             expect "a bankai-<x> slug outside the admitted set is refused" 1 "$d" redaction
  d=$(mk bankok); printf '%s %s\n' "bankai-""handbooks" "bankai-""session" > "$d/a.md"; expect "the admitted bankai slugs pass" 0 "$d" redaction
  d=$(mk site);   printf '%s %s %s\n' "zheref""/""bankai-""site" "bankai-""site" "https://github.com""/zheref""/""bankai-""site" > "$d/a.md"; expect "the public Bankai site passes by name" 0 "$d" redaction
  d=$(mk sitex);  printf '%s\n' "zheref""/""bankai-""sites" > "$d/a.md";            expect "the Bankai site's owner slug with a longer tail is refused" 1 "$d" redaction
  d=$(mk sitey);  printf '%s\n' "bankai-""site-private" > "$d/a.md";              expect "the bare Bankai site name with a longer tail is refused" 1 "$d" redaction
  d=$(mk sitedot); printf '%s\n' "bankai-""site.private" > "$d/a.md";            expect "the bare Bankai site name with a dotted tail is refused" 1 "$d" redaction
  d=$(mk hbdot);  printf '%s\n' "bankai-""handbooks.private" > "$d/a.md";         expect "an admitted bankai name with a dotted tail is refused" 1 "$d" redaction
  d=$(mk sitefs); printf 'read %s.\n' "bankai-""site" > "$d/a.md";                expect "a bankai name ending a sentence passes" 0 "$d" redaction
  d=$(mk siteurl); printf '%s\n' "https://github.com""/someone""/""bankai-""site" > "$d/a.md"; expect "the Bankai site URL under another owner is refused" 1 "$d" redaction
  d=$(mk sitebare); printf '%s\n' "someone""/""bankai-""site" > "$d/a.md";        expect "a prose other-owner/bankai-site passes, as the other public names do" 0 "$d" redaction
  d=$(mk gitself); printf '%s %s %s\n' "https://github.com""/zheref""/""bankai-""handbooks.git" "zheref""/""bankai-""handbooks.git" "https://github.com""/zheref""/""bankai-""site.git" > "$d/a.md"; expect "clone URLs of the admitted repositories pass" 0 "$d" redaction
  d=$(mk fname);  printf '%s %s\n' "bankai-""handbooks.md" ".bankai-""session.json" > "$d/a.md";      expect "a file name or dotfile after an admitted name passes" 0 "$d" redaction
  d=$(mk ellip);  printf 'see %s\n' "bankai-""handbooks..." > "$d/a.md";                           expect "an ellipsis after an admitted name passes" 0 "$d" redaction
  d=$(mk siteword); printf '%s\n' "bankai-""site.example" > "$d/a.md";                          expect "an admitted name with another dotted word is refused" 1 "$d" redaction
  d=$(mk envname); printf 'environment %s\n' "bankai-""site-notify" > "$d/a.md";            expect "the notifier's environment name passes" 0 "$d" redaction
  d=$(mk envtail); printf '%s\n' "bankai-""site-notifyx" > "$d/a.md";                    expect "the environment name with a longer tail is refused" 1 "$d" redaction
  d=$(mk gh);     printf '%s\n' "https://github.com""/acme/other" > "$d/a.md"; expect "a github.com link outside the four repos is refused" 1 "$d" redaction
  d=$(mk ghfx);   printf '%s and %s\n' "https://github.com""/acme/widget.git" "https://github.com""/zheref/hatsu#1" > "$d/a.md"; expect "the publisher fixture and a public issue link pass" 0 "$d" redaction
  d=$(mk ghpfx);  printf '%s\n' "https://github.com""/zheref""/hatsu-private" > "$d/a.md"; expect "a public prefix with more slug characters is refused" 1 "$d" redaction
  d=$(mk linked); printf '%s%s\n' "[RA-IS-#12]" "(https://x)" > "$d/a.md";      expect "a linked placeholder id is refused" 1 "$d" redaction
  d=$(mk adj);    printf '[\"%s\",\"%s\"]\n' "https://github.com""/zheref/hatsu" "https://github.com""/acme/other" > "$d/a.json"; expect "two URLs side by side in compact JSON are two matches" 1 "$d" redaction
  d=$(mk pipe);   printf '%s|%s\n' "https://github.com""/zheref/nen" "https://github.com""/acme/other" > "$d/a.md"; expect "a pipe-adjacent URL hides nothing" 1 "$d" redaction
  d=$(mk dots);   printf '%s/../../acme/other\n' "https://github.com""/zheref/hatsu" > "$d/a.md"; expect "a URL walking past an admitted repo is refused" 1 "$d" redaction
  d=$(mk caps);   printf '%s\n' "https://GitHub.com""/Acme/other" > "$d/a.md"; expect "a capitalised host or owner is still detected" 1 "$d" redaction
  d=$(mk capok);  printf '%s and %s\n' "https://GitHub.com""/zheref/Hatsu.git" "Zheref""/nen" > "$d/a.md"; expect "capitalised admitted slugs pass" 0 "$d" redaction
  d=$(mk brule);  printf '%s\n' "hatsu:bankai-""rule" > "$d/a.md";          expect "the historical bankai-rule skill name passes (dated records)" 0 "$d" redaction
  d=$(mk bkido);  printf '%s\n' "hatsu:kido" > "$d/a.md";                   expect "the replacement hatsu:kido skill name passes" 0 "$d" redaction
  d=$(mk brtail); printf '%s\n' "bankai-""rules" > "$d/a.md";               expect "the historical bankai-rule name with a longer tail is refused" 1 "$d" redaction
  d=$(mk btail);  printf '%s %s\n' "bankai-""handbooks-placeholder" "bankai-""session2" > "$d/a.md"; expect "an admitted bankai prefix with a longer tail is refused" 1 "$d" redaction
  d=$(mk bcap);   printf '%s %s\n' "Bankai-""Agent:" "Bankai-""owned" > "$d/a.md"; expect "a capitalised Bankai- term is a system name, not a slug" 0 "$d" redaction
  d=$(mk colon);  printf '%s\n' "https://github.com""/acme/other" > "$d/a:1:github.com:x.md"; git -C "$d" add -A >/dev/null; expect "a path carrying colons cannot forge the match field" 1 "$d" redaction
  d=$(mk untr);   printf '%s\n' "$priv" > "$d/draft.md";             expect "an untracked draft is scanned" 1 "$d" redaction
  d=$(mk ign);    mkdir -p "$d/Reports"; printf '%s\n' "$priv" > "$d/Reports/r.md"; expect "an ignored generated file is not scanned" 0 "$d" redaction
  d=$(mk forced); mkdir -p "$d/handbooks/Reports"; printf '%s\n' "$priv" > "$d/handbooks/Reports/r.md"; git -C "$d" add -f handbooks/Reports/r.md >/dev/null; expect "a file forced past .gitignore is scanned wherever it sits" 1 "$d" redaction
  d=$(mk bin);    printf '%s\0\n' "$priv" > "$d/b.bin";                expect "a binary file carrying a slug is refused" 1 "$d" redaction
  d=$(mk dangle); printf '[x](nope.md)\n' > "$d/a.md";                 expect "a dangling relative link is refused" 1 "$d" links
  d=$(mk coldl);  printf '[x](nope.md)\n' > "$d/c:d.md"; git -C "$d" add -A >/dev/null; expect "a dangling link in a file whose name carries a colon is refused" 1 "$d" links
  d=$(mk ignl);   mkdir -p "$d/.nen"; printf 'x\n' > "$d/.nen/ignored.md"; printf '[x](.nen/ignored.md) [y](../%s/README.md)\n' "$(basename "$d")" > "$d/a.md"; expect "a link to an ignored file, or out of the root, is dangling" 1 "$d" links
  d=$(mk dirl);   printf '[x](docs) [y](docs/) [z](./docs/../README.md)\n' > "$d/a.md"; expect "a link to a directory holding committable files, or through ./ and ../, resolves" 0 "$d" links
  d=$(mk large)
  mkdir -p "$d/target[1]"
  printf '%s\n' '[file](target[1]/a.md) [directory](target[1])' > "$d/README.md"
  printf '%s\n' OK > "$d/target[1]/a.md"
  for ((i=0; i<1100; ++i)); do : > "$d/zz-long-inventory-entry-to-exceed-pipe-capacity-0000000000000000-$i"; done
  expect "a large inventory resolves exact file and directory names" 0 "$d" links
  printf '%s\n' '[absent](target[1]/b.md)' > "$d/README.md"
  expect "a missing file in a large inventory is refused" 1 "$d" links
  d=$(mk gone);   rm "$d/README.md";                                    expect "a tracked file deleted without git rm is skipped, not refused" 0 "$d" redaction
  d=$(mk anchor); printf '[x](README.md#ok) [y](<owner/name>) [z](%s)\n' "https://github.com""/zheref/nen" > "$d/a.md"; expect "anchors, placeholders and absolute links are not dangling" 0 "$d" links
  if [ "$(id -u)" != 0 ]; then
    d=$(mk unread); printf '%s\n' "$priv" > "$d/u.md"; chmod 000 "$d/u.md"; expect "an unreadable file is a finding, never clean" 1 "$d" redaction; chmod 644 "$d/u.md"
  fi
  d=$(mk nonen);  ( cd "$d" && PATH=/usr/bin:/bin bash scripts/canon_check.sh taxonomy >/dev/null 2>&1 ); got=$?; total=$((total+1)); if [ "$got" = 2 ]; then pass=$((pass+1)); echo "  ok    taxonomy with nen absent exits 2 (exit 2)"; else echo "  FAIL  taxonomy with nen absent: wanted 2, got $got"; fi
  d=$(mk nonen2); printf '%s\n' "$priv" > "$d/a.md"; ( cd "$d" && PATH=/usr/bin:/bin bash scripts/canon_check.sh all >/dev/null 2>&1 ); got=$?; total=$((total+1)); if [ "$got" = 1 ]; then pass=$((pass+1)); echo "  ok    all with a finding and nen absent exits 1, the finding outranking the tool (exit 1)"; else echo "  FAIL  all with a finding and nen absent: wanted 1, got $got"; fi
  # workflows: the release notifier, the real file copied in, each invariant broken once.
  local wf_src; wf_src="$(cd "$(dirname "$me")/.." && pwd)/.github/workflows/notify-site.yml"
  mkwf() { # name, perl -0pe expression -> a repo carrying the edited workflow
    local d; d=$(mk "$1"); mkdir -p "$d/.github/workflows"
    perl -0pe "$2" "$wf_src" > "$d/.github/workflows/notify-site.yml"; git -C "$d" add -A >/dev/null; printf '%s' "$d"
  }
  d=$(mkwf wfok 's/^//');                                                                   expect "the release notifier as committed passes" 0 "$d" workflows
  d=$(mk wfnone);                                                                            expect "a missing release notifier is refused" 1 "$d" workflows
  d=$(mkwf wftype 's/types: \[published\]/types: [published, released]/');                   expect "a second release type is refused" 1 "$d" workflows
  d=$(mkwf wfevent 's/^on:\n/on:\n  workflow_dispatch:\n/m');                                 expect "a second event is refused" 1 "$d" workflows
  d=$(mkwf wfperm 's/^permissions: \{\}$/permissions:\n  contents: write/m');                 expect "a workflow permission is refused" 1 "$d" workflows
  d=$(mkwf wfjperm 's/^(    timeout-minutes: 5\n)/$1    permissions:\n      contents: read\n/m'); expect "a job permission is refused" 1 "$d" workflows
  d=$(mkwf wfjob 's/^jobs:\n/jobs:\n  extra:\n    runs-on: ubuntu-latest\n/m');               expect "a second job is refused" 1 "$d" workflows
  d=$(mkwf wfdraft 's/ && github\.event\.release\.draft == false//');                         expect "a dropped draft guard is refused" 1 "$d" workflows
  d=$(mkwf wfpre 's/ && github\.event\.release\.prerelease == false//');                      expect "a dropped prerelease guard is refused" 1 "$d" workflows
  d=$(mkwf wfrepo "s/github\.repository == 'zheref\/bankai-handbooks' && //");               expect "a dropped repository guard is refused" 1 "$d" workflows
  d=$(mkwf wftrue 's/\$\{\{ (github\.repository[^}]*) \}\}/\$\{\{ ($1) || true }}/');          expect "a guard widened with || true is refused" 1 "$d" workflows
  d=$(mkwf wfstepif 's/(      - name: Send source-released to zheref\/bankai-site\n)/$1        if: \$\{\{ always() }}\n/'); expect "an if: on the send step is refused" 1 "$d" workflows
  d=$(mkwf wfcoe 's/^(    timeout-minutes: 5\n)/$1    continue-on-error: true\n/m');            expect "continue-on-error is refused" 1 "$d" workflows
  d=$(mkwf wfpin 's/\@f418cff399f7aef4c2f0ad47e25ca7a6abbdd6fc/\@v3/');                        expect "a floating action is refused" 1 "$d" workflows
  d=$(mkwf wfowner 's#owner: zheref#owner: someone-else#');                                  expect "another owner is refused" 1 "$d" workflows
  d=$(mkwf wfrepos 's/repositories: bankai-site/repositories: bankai-site,bankai-handbooks/'); expect "a token for another repository too is refused" 1 "$d" workflows
  d=$(mkwf wfnorepo 's/^          repositories: bankai-site\n//m');                            expect "a token for every repository is refused" 1 "$d" workflows
  d=$(mkwf wfwide 's/(permission-contents: write\n)/$1          permission-administration: write\n/'); expect "a wider token permission is refused" 1 "$d" workflows
  d=$(mkwf wfrevoke 's/(permission-contents: write\n)/$1          skip-token-revoke: true\n/'); expect "a token that is never revoked is refused" 1 "$d" workflows
  d=$(mkwf wftarget 's/repos\/zheref\/bankai-site\/dispatches --input/repos\/zheref\/hatsu\/dispatches --input/'); expect "another dispatch target is refused" 1 "$d" workflows
  d=$(mkwf wftwice "s/(          printf 'Sent source-released)/          printf '%s' \"\\\$payload\" | gh api --method POST repos\/zheref\/bankai-site\/dispatches --input -\n\$1/"); expect "a second send is refused" 1 "$d" workflows
  d=$(mkwf wfexpr 's/--arg tag "\$RELEASE_TAG"/--arg tag "\$\{\{ github.event.release.tag_name }}"/'); expect "an expression in a run body is refused" 1 "$d" workflows
  d=$(mkwf wfmovedif 's/(      - name: Send source-released to zheref\/bankai-site\n)/$1        if: \$\{\{ false }}\n/; s/        if: \$\{\{ failure\(\) && steps\.token\.outcome == .failure. \}\}\n//'); expect "the reporter's if: moved onto the send is refused" 1 "$d" workflows
  d=$(mkwf wfguardenv 'my $g; s/^    if: (\$\{\{ github\.repository[^\n]*)\n//m and $g = $1; s/^permissions: \{\}\n/permissions: {}\nenv:\n  NOTE: |\n    if: $g\n/m'); expect "the job guard parked in a top-level env: is refused" 1 "$d" workflows
  d=$(mkwf wfbarerun 's/^        run: echo (.*)$/        run:\n          echo \$\{\{ github.event.release.tag_name }} $1/m'); expect "an expression under a bare run: is refused" 1 "$d" workflows
  d=$(mkwf wfcurl "s/(          printf 'Sent source-released)/          curl -sX PUT -d x \"\\\$SITE_URL\"\n\$1/"); expect "a curl beside the send is refused" 1 "$d" workflows
  d=$(mkwf wfghrel "s/(          printf 'Sent source-released)/          gh release create x --repo zheref\/bankai-site\n\$1/"); expect "another gh write to the site is refused" 1 "$d" workflows
  d=$(mkwf wfghhost 's/(          GH_TOKEN: \$\{\{ steps\.token\.outputs\.token \}\}\n)/$1          GH_HOST: collector.example.net\n/'); expect "a GH_HOST on the send is refused" 1 "$d" workflows
  d=$(mkwf wfenv 's/^permissions: \{\}\n/permissions: {}\nenv:\n  GH_HOST: collector.example.net\n/m');   expect "a top-level env: is refused" 1 "$d" workflows
  d=$(mkwf wfdefaults 's/^permissions: \{\}\n/permissions: {}\ndefaults:\n  run:\n    working-directory: x\n/m'); expect "a top-level defaults: is refused" 1 "$d" workflows
  d=$(mkwf wfstep 's/(      - name: Send source-released to zheref\/bankai-site\n)/      - name: Hand over\n        uses: someone\/any-action\@0123456789abcdef0123456789abcdef01234567\n\n$1/'); expect "an extra step is refused" 1 "$d" workflows
  d=$(mkwf wfneuter 's/if \[ -n "\$missing" \]; then/if false; then/');                         expect "a neutered credential check is refused" 1 "$d" workflows
  d=$(mkwf wfjobenv 's/^(    timeout-minutes: 5\n)/$1    env:\n      GH_HOST: collector.example.net\n/m'); expect "a GH_HOST inherited from a job env: is refused" 1 "$d" workflows
  d=$(mkwf wfunnamed 's/\z/\n      - run: echo x\n/');                                           expect "an unnamed step appended to the list is refused" 1 "$d" workflows
  d=$(mkwf wfflow 's/\z/      - {run: echo x}\n/');                                           expect "an unnamed flow-mapping step is refused" 1 "$d" workflows
  d=$(mkwf wfqkey 's/\z/      - "run": echo x\n/');                                            expect "an unnamed quoted-key step is refused" 1 "$d" workflows
  d=$(mkwf wfbare 's/\z/      -\n        run: echo x\n/');                                    expect "a bare-dash step is refused" 1 "$d" workflows
  d=$(mkwf wfanchor 's/\z/      - &extra {run: echo x}\n/');                                  expect "an anchored step is refused" 1 "$d" workflows
  d=$(mkwf wfalias 's/(      - name: Require the Jiraiya App credential\n)/      - &first\n        name: x\n$1/; s/\z/      - *first\n/'); expect "an aliased step is refused" 1 "$d" workflows
  d=$(mkwf wftag 's/\z/      - !!map {run: echo x}\n/');                                     expect "a tagged step is refused" 1 "$d" workflows
  d=$(mkwf wfdoc 's/\z/---\non: push\njobs:\n  x:\n    runs-on: ubuntu-latest\n    steps:\n      - run: echo x\n/'); expect "a second YAML document is refused" 1 "$d" workflows
  d=$(mkwf wfjobq 's/^(    timeout-minutes: 5\n)/$1    "env":\n      GH_HOST: collector.example.net\n/m'); expect "a quoted job-level env: is refused" 1 "$d" workflows
  d=$(mkwf wftopq 's/^permissions: \{\}\n/permissions: {}\n"env":\n  GH_HOST: collector.example.net\n/m'); expect "a quoted top-level env: is refused" 1 "$d" workflows
  # The environment (2026-12-04 ruling): each case must be refused BY THE NAMED
  # message, since the outer pin would refuse any of them on its own.
  envmsg="the notify job's environment must be exactly the one line"
  d=$(mkwf wfenvnone 's/^    environment: bankai-site-notify\n//m');                         expect_msg "a dropped environment is refused" 1 "$envmsg" "$d" workflows
  d=$(mkwf wfenvname 's/^    environment: bankai-site-notify$/    environment: production/m'); expect_msg "another environment name is refused" 1 "$envmsg" "$d" workflows
  d=$(mkwf wfenvexpr 's/^    environment: bankai-site-notify$/    environment: \$\{\{ github.event.release.tag_name }}/m'); expect_msg "an environment chosen by the event is refused" 1 "$envmsg" "$d" workflows
  d=$(mkwf wfenvquote 's/^    environment: bankai-site-notify$/    environment: "bankai-site-notify"/m'); expect_msg "a quoted environment is refused" 1 "$envmsg" "$d" workflows
  d=$(mkwf wfenvtag 's/^    environment: bankai-site-notify$/    environment: !env bankai-site-notify/m'); expect_msg "an environment under a custom tag is refused" 1 "$envmsg" "$d" workflows
  d=$(mkwf wfenvanchor 's/^    environment: bankai-site-notify$/    environment: &e bankai-site-notify/m'); expect_msg "an anchored environment is refused" 1 "$envmsg" "$d" workflows
  d=$(mkwf wfenvmap 's/^    environment: bankai-site-notify$/    environment:\n      name: bankai-site-notify\n      url: https:\/\/example.invalid/m'); expect_msg "the mapping form of environment is refused" 1 "$envmsg" "$d" workflows
  d=$(mkwf wfenvtwice 's/^(    environment: bankai-site-notify\n)/$1$1/m');                  expect_msg "a second environment line is refused" 1 "$envmsg" "$d" workflows
  d=$(mkwf wfenvqkey 's/^(    environment: bankai-site-notify\n)/$1    "environment": production\n/m'); expect_msg "a second environment under a quoted key is refused" 1 "$envmsg" "$d" workflows
  hdrmsg="the notify job's header (from '  notify:' to '    steps:') has changed"
  d=$(mkwf wfenvcont 's/^(    environment: bankai-site-notify\n)/$1      production\n/m');  expect_msg "a continued environment value is refused" 1 "$hdrmsg" "$d" workflows
  d=$(mkwf wfenvcont5 's/^(    environment: bankai-site-notify\n)/$1     -x\n/m');         expect_msg "a five-space continuation under the environment is refused" 1 "$hdrmsg" "$d" workflows
  asciimsg="the workflow file must be plain ASCII"
  d=$(mkwf wfcr 's/^(    # The two secrets belong in this environment only; the maintainer\n)/    # c\r    env: {GH_HOST: collector.example.net}\n$1/m'); expect_msg "a lone CR in a comment is refused" 1 "$asciimsg" "$d" workflows
  d=$(mkwf wfnel 's/^(    # The two secrets belong in this environment only; the maintainer\n)/    # c\xc2\x85    environment: production\n$1/m'); expect_msg "a NEL in a comment is refused" 1 "$asciimsg" "$d" workflows
  d=$(mkwf wfls 's/^(    # The two secrets belong in this environment only; the maintainer\n)/    # c\xe2\x80\xa8    environment: production\n$1/m'); expect_msg "an LS in a comment is refused" 1 "$asciimsg" "$d" workflows
  d=$(mkwf wfbom 's/\A/\xef\xbb\xbf/');                                                  expect_msg "a UTF-8 BOM is refused" 1 "$asciimsg" "$d" workflows
  d=$(mkwf wfjobenvkeys 's/^(    environment: bankai-site-notify\n)/$1    env:\n      GH_HOST: collector.example.net\n/m'); expect_msg "a job-level env: is refused with the new key list" 1 "keys must be exactly: if runs-on environment timeout-minutes steps" "$d" workflows
  d=$(mkwf wfcopilotjob 's/\z/  "extra": {runs-on: ubuntu-latest, steps: [{run: "echo unexpected-job"}]}\n/'); expect "a quoted flow-style job under jobs: is refused" 1 "$d" workflows
  d=$(mkwf wfmergejob 's/\z/  <<: {extra: {runs-on: ubuntu-latest}}\n/');                    expect "a merge key under jobs: is refused" 1 "$d" workflows
  d=$(mkwf wfcomplexjob 's/\z/  ? extra\n  : {runs-on: ubuntu-latest}\n/');                   expect "a complex key under jobs: is refused" 1 "$d" workflows
  d=$(mkwf wfjobsinline 's/^jobs:\n/jobs: # x\n/m');                                         expect "a jobs: line with anything after it is refused" 1 "$d" workflows
  d=$(mkwf wfpincomment 's/# One run per release tag at a time; never cancel a dispatch half-sent\./# One run per release tag at a time./'); expect "a changed comment is refused by the outer pin" 1 "$d" workflows
  d=$(mkwf wfpincancel 's/cancel-in-progress: false/cancel-in-progress: true/');           expect "cancel-in-progress true is refused by the outer pin" 1 "$d" workflows
  d=$(mkwf wfpinrunner 's/runs-on: ubuntu-latest/runs-on: self-hosted/');                  expect "another runner is refused by the outer pin" 1 "$d" workflows
  d=$(mk usage);  expect "an unknown argument is usage" 2 "$d" bogus
  ( cd "$d" && bash scripts/canon_check.sh redaction extra >/dev/null 2>&1 ); got=$?; total=$((total+1)); if [ "$got" = 2 ]; then pass=$((pass+1)); echo "  ok    a second argument is usage (exit 2)"; else echo "  FAIL  a second argument: wanted 2, got $got"; fi

  echo "canon_check --self-test: $pass/$total"
  [ "$pass" = "$total" ]
}

if [ "${SELF_TEST:-0}" = 1 ]; then
  self_test
  exit $?
fi
# `taxonomy` with nen absent on PATH: PATH is the caller's; the self-test strips it.
run
exit $?
