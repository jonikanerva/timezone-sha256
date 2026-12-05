@DOCTRINE.md
@VISION.md
@STACK.md

# CLAUDE.md — operating contract for Claude Code

## Project authority

This project adopts `DOCTRINE.md`. Read the three imported files and this
contract before delivery work. Reuse context that you already read. Search
`docs/adr/` only when a decision affects the task. The issue or the owner's
request supplies the scope.

`VISION.md` owns product intent. `DOCTRINE.md` owns quality, delegated
responsibility, and escalation. `STACK.md` owns technology, commands, and
evidence. This contract owns Claude Code coordination and Git practice.
Surface contradictions. Do not silently choose the weaker rule.

## Delivery and delegation

The primary agent is the lead. The lead orchestrates the delivery task. The
lead delegates implementation and review to separate subagent contexts. The
reviewer never edits product files. Give the reviewer the criteria and the
raw evidence, not the implementer's conclusion.

At the start of a delivery task, apply the dependency freshness and
vulnerability rules of `DOCTRINE.md` P7.

## Xcode and verification

Build, test, and project changes go through the Xcode MCP tools
(`mcp__xcode__*`). Keep `timezone.xcodeproj` open in Xcode for these tools.
The `Makefile` targets are the command-line entry points. `STACK.md` §3 maps
them to `$FORMAT_CMD`, `$LINT_CMD`, `$BUILD_CMD`, `$TEST_CMD`, and
`$VERIFY_CMD`. Never invent a successful command. Run the full `$VERIFY_CMD`
once for each version to merge, as `DOCTRINE.md` P9 assigns it.

A review PASS covers the reviewed version only. Before merge, confirm the PR
head, the base, the required checks, and the review. Do not change repository
settings.

## Git and audit trail

- Never commit or push to `main`. Never force-push to `main`.
- Use `feat|fix|chore|docs/<topic>` branches, lowercase, at most 50 characters.
- `docs/PLAN.md` and `docs/reference-location-rows.png` are local planning
  files. Never commit them.
- Stage files by name. Never use `git add -A`, `git add .`, `git clean`, or
  `git stash -u`.
- Commits are GPG-signed. Use Conventional Commits and explain why.
- End agent commits with `Co-Authored-By: <agent name> <noreply@anthropic.com>`.
- A feature-branch history rewrite uses `--force-with-lease`.
- Merge with a merge commit, never squash.
- Open and update pull requests with the host's pull request tools. The `gh`
  CLI needs network access outside the sandbox.
- Keep backlog and history as `DOCTRINE.md` P8 states.

## Language and safeguards

Write repository and GitHub text in English with the writing rules of
`DOCTRINE.md` P8. Chat with the owner in Finnish.

Prefix resource-heavy commands (builds, tests, compilation) with
`nice -n 19`. Do not use `taskpolicy -b`. Never raise the priority of agent
work.

Never bypass hooks, weaken permissions, read secret files, or recursively
delete broad project paths.
