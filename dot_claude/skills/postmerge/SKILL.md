---
name: postmerge
description: >
  Reconcile local git state after a PR has merged upstream. Use this skill
  proactively whenever the user says a PR merged and local state needs to
  catch up, or asks for post-merge cleanup of its worktree or branch, even if
  they ask for only part of it (e.g. just
  "pull main"). This skill exits any active worktree, removes it, deletes
  the merged feature branch, fast-forwards the default branch from the
  remote.
argument-hint: "[pr-number-or-url] [--auto]"
---

# Post-Merge Cleanup

Leave and remove the worktree, delete the merged branch, and fast-forward
the default branch once
the PR has landed.

If the user asks for only part of the workflow (e.g. "pull main"), run only
the phases that part needs.

## Arguments

- **Optional positional**: a PR number (`14`) or URL
  (`https://github.com/org/repo/pull/14`). If provided, the skill uses it
  to verify the merge rather than resolving from the current branch.
- **`--auto`**: skip prompts on the safe path - PR verified merged, branch
  merged to the remote default branch. `--auto` still refuses risky
  operations (`git branch -D`, discarding uncommitted changes).

Parse `--auto` anywhere in arguments; treat the first non-flag token as
the PR identifier.

---

## Phase 0: Sanity checks and state survey

Before any mutation, record the state that later phases depend on:

- **MAIN_REPO**: the main working tree, which is the first entry of
  `git worktree list`, even when cwd is inside a linked worktree.
- **CURRENT_WORKTREE**: the worktree path when cwd is inside a linked
  worktree, otherwise `null`.
- **DEFAULT_BRANCH**: from `git symbolic-ref refs/remotes/origin/HEAD`. If
  that ref is missing, use the first of `main`, `master`, `trunk` that
  exists locally.
- **GH_AVAILABLE**: whether `gh` is on PATH. Without it, warn and use the
  git-only merge check in Phase 2.

Stop with a clear error if cwd is not inside a git repository or there is
no remote named `origin`.

---

## Phase 1: Identify target branch and PR

### If the user supplied a PR identifier

Use it directly with `gh pr view <id> --json headRefName,state,mergedAt,url`.

### If the session is inside a worktree

The branch is `git -C <worktree> branch --show-current`. Cross-check with
`git worktree list` to confirm the worktree-to-branch mapping.

### If the session is in the main repo

List worktrees. If exactly one non-main worktree exists and its branch
has no unpushed commits (i.e. the branch has been pushed and likely
merged), propose that worktree. If multiple worktrees exist, ask the user
to pick one with AskUserQuestion: one option per worktree, labeled with its
branch name and described by its path.

With `--auto`: if exactly one non-main worktree exists, pick it silently.
If multiple exist, still prompt - `--auto` does not guess between real
options.

Record:

- **TARGET_WORKTREE**: the worktree path (or `null` if the user is just
  asking for a "pull main" with no worktree involved).
- **TARGET_BRANCH**: the branch to delete. Must not equal DEFAULT_BRANCH.

### Safety gates

Refuse to proceed if `TARGET_BRANCH == DEFAULT_BRANCH`. That would mean
deleting `main`, which is never what the user wants.

If TARGET_BRANCH belongs to a `gh stack` stack, use the gh-stack skill's
After a PR Merges flow instead.

---

## Phase 2: Verify the PR is merged

Cleanup is destructive. Verify the PR actually merged before touching
local state.

### Preferred: gh

```bash
gh pr list --head "$TARGET_BRANCH" --state merged --json number,url,mergedAt,mergeCommit --limit 1
```

A non-empty result with `mergedAt` set confirms the merge. If the result
is empty, try `--state all` to see if the PR exists at all (open, closed
without merge).

### Fallback when gh is unavailable

After `git fetch`, check whether the branch's tip commit is reachable
from `origin/<DEFAULT_BRANCH>`:

```bash
git fetch origin --quiet
git merge-base --is-ancestor "$(git rev-parse "$TARGET_BRANCH")" "origin/$DEFAULT_BRANCH" && echo merged || echo not-merged
```

If `merged`, the branch's commits are part of the default branch. This
covers both merge-commit and squash-merge cases where the exact commit
still appears.

**Squash-merge edge case**: GitHub's squash strategy produces a new
commit hash; `--is-ancestor` will return false. If `gh` is available,
prefer the API check. If `gh` is not available and the fallback fails, ask
with AskUserQuestion whether to proceed. Offer "Cancel" first (verify the
merge manually, then re-run) and "Proceed" second (the user confirmed the
merge out-of-band).

With `--auto`: refuse to proceed. This is exactly the kind of risky
guess `--auto` must not make.

Record:

- **PR_URL** and **PR_NUMBER** if gh produced them. Used in the final
  report.

---

## Phase 3: Exit the worktree if active

If CURRENT_WORKTREE matches TARGET_WORKTREE, we are about to delete the
directory the session is running inside. Leave it first.

### If the session entered via EnterWorktree

```
ExitWorktree(action: "keep")
```

Do not pass `action: "remove"` - ExitWorktree refuses to remove worktrees
it did not itself create, such as a worktree entered with EnterWorktree's
`path` argument. `action: "keep"` always
works and leaves the on-disk worktree for Phase 4 to delete explicitly.

After ExitWorktree, the session cwd is the main repo root.

### If the session was started inside the worktree (no EnterWorktree call)

A `cd` does not carry over between Bash calls, and the session's start
directory is about to be deleted. Run every later command with
`git -C "$MAIN_REPO"` or absolute paths.

### If CURRENT_WORKTREE does not match TARGET_WORKTREE

Nothing to exit. Skip to Phase 4.

---

## Phase 4: Remove the worktree

```bash
git -C "$MAIN_REPO" worktree remove "$TARGET_WORKTREE"
```

### Handling uncommitted changes

`git worktree remove` refuses if the worktree is dirty. If that happens, ask
with AskUserQuestion. Offer "Cancel (recommended)" first, to inspect the
changes because they may be work in progress, and "Force remove" second,
which discards all uncommitted changes and removes the worktree.

With `--auto`: never force. Stop and surface the dirty files.

"Force remove" passes `--force`. Only use this after explicit user
approval, even when running in an automated mode.

---

## Phase 5: Delete the local branch

```bash
git -C "$MAIN_REPO" branch -d "$TARGET_BRANCH"
```

`-d` (lowercase) refuses to delete unmerged branches. That is the safe
default.

### If -d fails (branch shows as unmerged locally)

After a merge-commit merge, the branch becomes reachable only once the
default branch is pulled: run Phase 6 first (fetch + pull), then retry `-d`.

After a squash or rebase merge, the merged commits have new hashes, so the
pull does not make the branch reachable and `-d` can keep failing. When gh
confirmed the merge, compare the branch tip with the PR's head commit
(`gh pr view "$PR_NUMBER" --json headRefOid`), then ask with
AskUserQuestion:

- If they match, the branch holds nothing that the PR did not merge. Say so,
  and offer "Force delete (recommended)", which runs `git branch -D`, before
  "Cancel".
- If they differ, the branch has commits that never reached the PR. List
  them, and offer "Cancel (recommended)", to keep the branch and
  investigate, before "Force delete", whose commits are then recoverable
  only from the reflog.

With `--auto`: refuse to force. `-D` destroys recoverable-only-via-reflog
commits and is never safe to automate.

---

## Phase 6: Fetch and fast-forward the default branch

```bash
git -C "$MAIN_REPO" fetch origin
git -C "$MAIN_REPO" checkout "$DEFAULT_BRANCH"
git -C "$MAIN_REPO" pull --ff-only origin "$DEFAULT_BRANCH"
```

### Why `--ff-only`

It refuses to create a merge commit if `HEAD` has diverged. Divergence
on the default branch in a cleanup workflow is always a surprise -
surface it rather than paper over it with a merge commit.

### If the fast-forward fails

The local default branch has commits not in origin. Ask with
AskUserQuestion. Offer "Inspect and cancel (recommended)" first, which stops
and shows `git log origin/<default>..<default>`, and "Reset to origin
(destructive)" second, which runs `git reset --hard origin/<default>` and
loses the local commits.

With `--auto`: cancel and report. Never reset --hard without explicit
approval.

### If the user was not already on DEFAULT_BRANCH

Record the original branch so the final report notes the checkout
change. Do not silently leave the user on a different branch than they
started on unless the original branch was the one we just deleted.

---

## Phase 7: Final report

Print a concise summary:

```
Post-merge cleanup complete.

Merged PR: <PR_URL or "not linked via gh">
Worktree removed: <path or "none">
Branch deleted: <branch>
Default branch: <name> now at <short sha> <subject>
Skipped: <anything that was declined or errored>
```

If any phase was skipped (dirty tree kept, unmerged branch not force-
deleted, diverged main not reset), list it under "Skipped" so the user
can follow up.

---

## Guidelines

- **Idempotent**: running `/postmerge` twice should be safe. If the
  worktree is already gone, skip Phase 4 cleanly. If the branch is
  already deleted, skip Phase 5. Only fail when there is something
  dangerous to skip.
- **Verify before destroying**: Phase 2 (PR merged?) and Phase 6
  (fast-forward, not merge) are the two safety gates. Do not relax
  either one in `--auto` mode.
- **Defer to the user on risky calls**: force-remove, force-delete,
  reset-hard all require explicit confirmation. `--auto` means "skip
  prompts on the safe path", not "take the fast path through danger".
- **Surface, do not silence**: if a phase is skipped, the final report
  names it. The user should never learn about skipped cleanup by
  noticing later.
- **Wait with watch-pr**: `/postmerge` handles cleanup; the `watch-pr`
  skill handles the pre-merge watch and invokes `/postmerge` on merge.
