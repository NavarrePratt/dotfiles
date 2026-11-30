---
name: git-commit
description: Create logically grouped, atomic git commits with commit messages that match the repository's style. Use this skill whenever you commit changes to a git repository, including when you split changes into separate commits or stage part of a file.
allowed-tools:
  - Bash
  - Read
  - Edit
---

# Git Commit Skill

This skill helps you create well-structured, atomic git commits with properly formatted commit messages.

## Before Committing

Reflect on the work you just completed. When an unresolved decision materially affects what gets committed (a judgment call made without checking, a deferred edge case, a default picked among viable options, or a trade-off that could reasonably go the other way), raise it with AskUserQuestion before committing. Don't block on low-risk details that the approved task already settles.

## Task Overview

Read `git status`, `git diff HEAD` (use `git diff --cached` when `HEAD` does not exist yet), and `git log --oneline -20` (skip it when there are no commits yet). Group the changes so that each commit holds one logical change with minimal scope. Use `git add -p` when one file contains changes that belong in different commits. Then write each message by the rules below and create each commit as described under Create Each Commit.

## Commit Message Format Detection

Before writing any commit message, read the recent history and match its style. Use Conventional Commits only when most recent commits use them, and match the capitalization, punctuation, and structure of existing commits.

### Conventional Commits Format

When the history uses Conventional Commits, write `<type>[(scope)]: <description>` and use the types and scopes that the history already uses.

## Git Commit Message Best Practices

For a traditional subject, use the imperative mood, so that the subject completes "If applied, this commit will ...". Capitalize it, leave off the trailing period, and keep it to about 50 characters. Separate any body from the subject with a blank line and wrap the body at 72 characters.

Default to a subject-only message. Add a body only when it gives context that the subject and diff do not: why the change was made, or a non-obvious consequence. Keep the body to one short paragraph unless the change is unusually risky or surprising. Leave out walkthroughs of files, functions, helpers, or implementation steps; lists of the tests added or what each test asserts; pre-answered reviewer questions and alternatives considered; and prose that repeats the subject.

Put broad motivation, review context, design history, and detailed test
coverage in the PR description or linked design doc, not the commit
message.

### No Fragile Counts

Never include specific counts of items (tests, files, functions, endpoints, etc.) in commit
subjects or bodies. These counts go stale before the commit is even pushed - a rebase, amend,
or fixup changes the number and the message becomes a lie. Describe what was done, not how many.

## Create Each Commit

Stage one group, then commit it. Use `git commit -m "subject"` for a subject-only message. For a multi-line message, write the message to a temp file and pass it with `-F`, because a heredoc inside `-m "$(...)"` can pick up ANSI escape codes from the terminal:

```bash
msg="$(mktemp)"
cat > "$msg" <<'EOF'
subject line

body paragraph explaining why
EOF
git commit -F "$msg"
rm "$msg"
```

Check each commit with `git show`. After the last commit, `git status` shows only the changes that you meant to leave uncommitted.

## Escape Codes in Commit Messages

Commit messages should be plain ASCII. If you ever see garbage like `^[[1m^[[30m` or `[0m[35m` in `git log`, ANSI codes leaked in — usually from piping colored CLI output (`grep --color`, `ls --color`, issue tracker descriptions) into a message. Don't copy colored terminal output into commit bodies; paraphrase instead.

To sanity-check a commit:
```bash
git log -1 --format=%B | grep -c $'\x1b'
```
`0` means the message is clean. Any higher number means an ESC byte (start of an ANSI sequence) is present.

## Notes

- Do not push unless the user explicitly asks. Pushing is a remote write.
- Verify authorship and commit details before you amend a commit.

