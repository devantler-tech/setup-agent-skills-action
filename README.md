# Setup Agent Skills

Install [agent skills](https://agentskills.io) in a GitHub Actions job, for one or more coding agents
at once. List the skills you want, pin the ones you have reviewed, and GitHub Copilot, Claude Code or
another agent can use them in the same job.

## Usage

```yaml
steps:
  - name: Checkout
    uses: actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1 # v7.0.1

  - name: Install agent skills
    uses: devantler-tech/setup-agent-skills-action@a039f6960335c37e59b54fa97409ce66605b98b3 # v1.1.0
    with:
      agents: |
        github-copilot
        claude-code
      skills: |
        github/awesome-copilot git-commit
        fluxcd/agent-skills gitops-knowledge
```

Each line in `skills` is `<owner/repo> <skill>[@pin]`. The pin is a tag, a branch or a commit. Without
one, you get the newest release, or the default branch when the repository has no releases.
Two skills with the same name from different repositories would share a folder, so the second one is refused.

A skill is instructions your agent follows, so read it before you install it, and pin it to the commit
you read:

```yaml
skills: |
  devantler-tech/agent-plugins plugins/engineering-practices/skills/ways-of-working@dc62d7fc09d62602d45da43e31cb1c3998bf05c5
```

### Install into your own folder

Set `dir` when a tool reads skills from a folder you choose, such as a review job that should not change
your checkout. Each skill is installed there once, so `agents` and `scope` are ignored:

```yaml
with:
  dir: ~/review-skills
  skills: |
    github/awesome-copilot git-commit
```

`dir` needs v1.1.0 or newer. The examples pin verified releases. Check the
[action releases](https://github.com/devantler-tech/setup-agent-skills-action/releases) for a newer version.

## Works well with

- [Update Agent Skills](https://github.com/devantler-tech/update-agent-skills-action) updates the skills
  you keep in your repository, so you can review each new version in a pull request. It leaves pinned
  skills alone.
- [Guard Installed Skill Edits](https://github.com/devantler-tech/guard-installed-skill-edits-action)
  stops edits to an installed skill that the next update would remove.

You need no lockfile. The [`gh skill`](https://github.blog/changelog/2026-04-16-manage-agent-skills-with-github-cli/)
command writes each skill's source into its own `SKILL.md`.

## Inputs

| Name                            | Description                                                                                                                                                                                                                                             | Required | Default               |
|---------------------------------|---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------|----------|-----------------------|
| `skills`                        | Newline list of `<owner/repo> <skill>[@pin]`. `@pin` is an optional tag/branch/SHA. `#` comments and blank lines are allowed.                                                                                                                           | Yes      | —                     |
| `agents`                        | One or more agents passed to `gh skill install --agent`, separated by whitespace, commas, or newlines (e.g. `github-copilot claude-code`). Each skill is installed once per agent. See `gh skill install --help` for the full list of supported agents. | No       | `github-copilot`      |
| `scope`                         | Value passed to `gh skill install --scope` (`project` or `user`)                                                                                                                                                                                        | No       | `project`             |
| `dir`                           | Folder to install into, passed to `gh skill install --dir`. Each skill is installed there once, so `agents` and `scope` are ignored.                                                                                                                    | No       | `""`                  |
| `gh-version`                    | Minimum required `gh` version (must support `gh skill`)                                                                                                                                                                                                 | No       | `2.90.0`              |
| `github-token`                  | GitHub token exposed to `gh` as `GH_TOKEN`                                                                                                                                                                                                              | No       | `${{ github.token }}` |
| `experimental-rate-limit-retry` | Opt in to five install attempts with waits of 60, 120, 240, and 240 seconds (eleven minutes total, plus command runtime). Off keeps the shared fast retry defaults. See [Rate-limit retries](#rate-limit-retries).                                      | No       | `false`               |

## Outputs

| Name               | Description                                                                                                                                                 |
|--------------------|-------------------------------------------------------------------------------------------------------------------------------------------------------------|
| `installed-skills` | Newline-separated list of `source/skill-name[@pin]` entries that were installed (listed once per skill, regardless of how many agents it was installed for) |

## Requirements

- A trusted runner-provided `gh` with `gh attestation` support. If it is older than **2.90.0** (and therefore lacks `gh skill`), this action downloads the required GitHub CLI release archive on Linux or macOS (amd64/arm64) and verifies its GitHub artifact attestation before installation. Windows runners must pre-install `gh >= 2.90.0`.

## Rate-limit retries

GitHub recommends waiting at least one minute after a secondary rate limit when
response headers are unavailable, followed by exponential backoff.
The opt-in follows that [fallback policy](https://docs.github.com/en/rest/using-the-rest-api/rate-limits-for-the-rest-api#exceeding-the-rate-limit),
with a four-minute cap per wait and five total attempts. A successful install
returns immediately; an exhausted retry sequence fails with the CLI's exit status.
The policy applies to all failed skill-install commands, since the CLI does not
expose the response headers needed to distinguish rate-limit classes reliably.

This option does not guarantee recovery from a primary hourly quota or honor a
server-provided reset deadline that the CLI does not expose. Keep it disabled
until real burst recovery is evaluated for the consumer, as tracked in
[#288](https://github.com/devantler-tech/.github/issues/288).

## Maintainers

Release and release-recovery steps are in [Releasing](docs/releasing.md). Repository conventions are in
[`AGENTS.md`](AGENTS.md).
