#!/usr/bin/env bash
# Two skills that share a folder must not silently replace each other. Runs the action's real install
# step against a fake `gh` that records each install.
set -euo pipefail

repo_root="${1:-$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)}"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/bin"
yq -r '.runs.steps[] | select(.id == "install") | .run' "$repo_root/action.yml" >"$tmp/install.sh"

cat >"$tmp/bin/gh" <<'SH'
#!/usr/bin/env bash
if [[ $1 == --version ]]; then
  echo "gh version $FAKE_VERSION (2026-01-01)"
  exit 0
fi
printf '%s %s\n' "$3" "$4" >> "$CALLS"
SH
chmod +x "$tmp/bin/gh"

# run_case <name> <expected exit> <expected installs> <dir> <skills>
run_case() {
  local name=$1 expected_status=$2 expected_calls=$3 dir=$4 skills=$5 status=0 calls
  : >"$tmp/calls"
  : >"$tmp/output"
  PATH="$tmp/bin:$PATH" CALLS="$tmp/calls" FAKE_VERSION="${FAKE_VERSION:-2.92.0}" GITHUB_ACTION_PATH="$repo_root" \
    GITHUB_OUTPUT="$tmp/output" INPUT_SKILLS="$skills" INPUT_AGENTS=claude-code \
    INPUT_SCOPE=project INPUT_DIR="$dir" bash "$tmp/install.sh" >"$tmp/log" 2>&1 || status=$?
  calls=$(wc -l <"$tmp/calls" | tr -d ' ')
  if [[ $status != "$expected_status" || $calls != "$expected_calls" ]]; then
    cat "$tmp/log" >&2
    echo "::error::$name: expected exit $expected_status and $expected_calls installs, got $status and $calls" >&2
    exit 1
  fi
  echo "PASS: $name"
}

run_case same-name-refused 1 1 '' $'owner-a/skills review\nowner-b/skills review'
if ! grep -q "::error::.*'review'.*'owner-a/skills'.*'owner-b/skills'" "$tmp/log"; then
  echo "::error::the message must name the skill and both sources" >&2
  exit 1
fi
if grep -q owner-b "$tmp/output"; then
  echo "::error::a refused skill must not be reported as installed" >&2
  exit 1
fi
run_case same-name-refused-in-dir 1 1 "$tmp/skills" $'owner-a/skills review\nowner-b/skills review'
run_case same-folder-from-paths-refused 1 1 '' $'a/x team/review@v1\nb/y skills/review/SKILL.md'
run_case trailing-slash-refused 1 1 '' $'a/x review\nb/y skills/review/'
run_case later-skills-still-installed 1 2 '' $'a/x review\nb/y review\nb/y other'
run_case same-skill-twice 0 2 '' $'owner-a/skills review\nowner-a/skills review'
run_case same-source-spelled-differently 0 3 '' \
  $'Owner-A/Skills review\nowner-a/skills skills/review\nhttps://github.com/owner-a/skills.git review'
run_case same-source-as-url 0 6 '' \
  $'a/x review\ngithub.com/a/x review\ngit@github.com:a/x.git review\nssh://git@github.com/a/x.git review\nhttp://www.github.com/a/x// review\na/x skills/review/'
run_case similar-names 0 5 '' $'a/x review\nb/y review-code\nb/y review/deep\na/x 1.0\nb/y 1'
run_case name-ends-in-other-name 0 2 '' $'a/x code-review\nb/y review'
run_case name-is-not-a-pattern 0 2 '' $'a/x review\nb/y re?iew'
# gh 2.90 and 2.91 install a skill with a folder in its name into that folder.
for FAKE_VERSION in 2.90.0 2.91.0; do
  run_case "folders-kept-apart-by-gh-$FAKE_VERSION" 0 2 '' $'a/x team/review\nb/y skills/review/SKILL.md'
  run_case "same-name-refused-with-gh-$FAKE_VERSION" 1 1 '' $'a/x review\nb/y review'
  run_case "same-path-refused-with-gh-$FAKE_VERSION" 1 3 '' \
    $'a/x review\nb/y skills/review\na/x skills/team/review/SKILL.md\nb/y team/review\nb/y other'
done
