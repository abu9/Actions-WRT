# Change and Testing Policy

Use this policy for Actions-WRT changes. Prove the required behavior with the lowest useful cost and report results accurately.

## 1. Principles

- Inspect the repository state and complete affected execution path before editing.
- Prefer official documentation and source for the exact upstream revision.
- Make the smallest change that fixes a demonstrated problem.
- Preserve existing architecture and user-selected behavior.
- Keep production implementation separate from validation assets. Tests are temporary, scoped to the current change, and must not become persistent repository tests; keep isolated validation assets on `test/*` and agent documentation on `agents`.
- Run applicable checks yourself in GitHub-hosted Actions whenever remote execution is available. Do not substitute user-side local Docker or shell execution for Agent-run validation.
- Never describe an unrun check as PASS or a mock as a real build.

### Implementation simplicity

- Design the control flow and data flow before implementation; identify inputs, outputs, processing stages, and required invariants.
- Prefer the smallest clear implementation. Avoid repeated traversal, unnecessary intermediate state, wrappers, generic abstractions, and extra logging or defensive checks unless a concrete requirement justifies them.
- After functional checks pass, perform a separate structural review. Look for removable code, duplicated work, unnecessary functions or variables, and logic that can be combined without weakening correctness, safety, or readability.
- Treat line count as a review signal, not a target or acceptance threshold. A longer script is acceptable when its distinct responsibilities or required edge cases justify it; shortening alone is not an improvement.
- Complete both behavioral validation and structural review before considering the change ready.


## 2. Before editing

1. Read the applicable documents on the `agents` branch.
2. Record base branch/HEAD and working branch/HEAD.
3. Inspect callers, reusable workflows, job dependencies, conditions, inputs/outputs, containers, and artifact paths.
4. Inspect the selected device config and its scripts/patches when relevant.
5. For failures, find the first substantive failing step and inspect its logs.
6. Classify the change and choose the minimum validation level below.

Do not assume the previous source branch, commit, cache state, or runner behavior is still current.

### Agent-documentation change gate

This gate is mandatory before changing any file on the `agents` branch.

1. Read all four current agent documents at the live `agents` HEAD. Identify which document owns the rule; do not add architecture guidance to the testing policy or vice versa.
2. Review the proposed change against the complete current guidance. Check for existing coverage, contradictions, duplication, unnecessary scope, privacy issues, and whether each requirement is specific and enforceable.
3. Prefer correcting or clarifying an existing rule over appending another rule. Keep the change to the minimum necessary files and wording. Do not add task notes, speculative guidance, or historical details unless they are needed as a reusable reference.
4. If the proposal conflicts with existing guidance, duplicates it without adding value, or cannot be made sufficiently precise and concise, stop and resolve the proposal with the user before editing.
5. After editing, review the complete diff and re-read all four documents for consistency, cross-references, and accidental duplication. Report the exact files and checks, then wait for the user's explicit authorization to commit and push the reviewed changes to `agents`. Approval of the proposed content alone is not publication authorization. Approval applies only to the exact reviewed diff; any subsequent content change requires renewed approval before publication.

## 3. Branch and promotion rules

### Task-scoped work and optional test branches

- Start one focused `work/<purpose>` branch from the current `main` unless the user specifies another base. Record the base SHA and the initial HEAD of each branch actually used.
- Keep only production implementation on `work/*`. Do not add persistent regression-test files or test infrastructure to `work/*` or `main`. Create validation scripts, fixtures, and mock workflows only for the current change; keep committed temporary validation assets on `test/*`, or run uncommitted/local checks without adding them to a production branch.
- Create `test/<purpose>-YYYYMMDD` only when validation genuinely needs isolation, such as temporary fixtures, a mock workflow with branch-specific triggers or permissions, an alternate candidate, or a separate validation job graph. Base it on the exact work commit under test and keep only validation-specific assets there.
- An explicit request to implement, fix, or add a feature authorizes routine operations within that task's scope on `work/*` and, when needed, `test/*`: create the required branches, make coherent commits, push task branches, synchronize work into an active test branch, and run agreed low-cost validation. Do not request separate approval for each normal step. This does not authorize real builds or operations listed as requiring separate approval below.
- A request to review, investigate, explain, or propose a plan is read-only unless the user also authorizes implementation. Keep branch names, files, and changes within the named task.
- When a test branch is used, it must contain the exact work commit being tested plus its test-only assets. A test branch created before the production candidate must receive the relevant work commit before its results count as validation of that implementation.
- If work changes while the test branch is active, synchronize the updated work commit into test without discarding test-only files, then rerun affected checks. Make production fixes on work, not only on test. Use a non-destructive merge or cherry-pick strategy appropriate to the existing graph; do not reset or rewrite a published test branch as a shortcut.
- Test branches are disposable validation environments, not promotion sources. Promote only approved production implementation from work; never promote temporary tests, fixtures, mock workflows, or test-only configuration, and never merge test wholesale into main.
- Keep agent documentation on `agents`. A specific user request to update agent documentation authorizes editing the relevant files on `agents` for that documentation task only. Commit and push are permitted only after the user explicitly approves the reviewed diff under Section 2. This does not authorize production changes or promotion to `main`.

### Commits, promotion, and exceptional operations

- Group changes into coherent, reviewable commits. Prepare the complete contents of all files belonging to a change set before committing; never let the number of commits track the number of files, API calls, tool invocations, or edits. A cohesive multi-file change usually belongs in one commit. Multiple commits are appropriate for genuinely independent changes, meaningful milestones, separately reviewable units, or when requested. Do not combine unrelated work solely to lower the count.
- Do not impose a fixed commit-count target on any branch, including `agents`. The `agents` branch is documentation-only, but may contain multiple commits for distinct, coherent updates. Do not reset it to a single root commit on every update.
- If a branch's commit count grows unusually quickly (for example, dozens of commits in a short period), pause further writes and inspect the graph, messages, changed-file overlap, and write mechanism. Identify accidental per-file/per-operation commits versus genuinely separate work. Fix the process first; consolidate only fragmented commits that belong to the same coherent change set, and retain meaningful independent commits.
- For a multi-file change intended as one commit, avoid sequential GitHub Contents API writes because each file operation creates its own commit. Prepare the blobs and publish one tree/commit, then move the branch ref once with an expected-SHA check.
- Updating `main` is a promotion step and always requires separate explicit user confirmation. Before asking, present the current main HEAD, exact production files/diff to promote from work, validation results including checks not run, and the proposed commit/merge method. Recheck main immediately before promotion.
- Do not create, open, or use pull requests unless the user explicitly requests a PR. A PR is not a default review, approval, or promotion gate for this repository.
- Real build dispatch requires the authorization in Section 5. Published remote-ref rewrites and resource deletion require the separate authorization and safeguards in Section 10. Keep expected-SHA/lease checks when moving refs.
- Do not impose a review pause after every ordinary work/test commit. Report the resulting commits, branch heads, checks, and any remaining blockers at meaningful task milestones.

## 4. Change classes and minimum checks

| Change | Minimum useful validation |
|---|---|
| Documentation | Review factual claims, links, paths, commands, and privacy |
| Workflow structure/conditions | actionlint; inspect all callers and conditions |
| Embedded shell | actionlint with ShellCheck integration; focused mock where practical |
| Standalone shell | ShellCheck on changed scripts; targeted input tests |
| Config/source routing | Valid, invalid, and mismatched input tests |
| Artifact handling | Execute the production logic with fake tools; test success and failure cases |
| Build orchestration/cache | Static checks, route tests, cache/fingerprint review, then narrow integration if needed |
| Package/device behavior | Package/config checks and a target-specific integration build when necessary |
| Signing/release | Positive and negative verification of signatures, checksums, permissions, and outputs |

If a required check cannot run, report BLOCKED or NOT RUN with the reason. Run the required checks yourself; do not ask the user to execute local commands as a substitute.

## 5. Real-build authorization gate

A real compilation or build-workflow dispatch is not the default validation step. Use static checks, mocks, and routing tests first.

- Run a real build only when the user explicitly requests it or explicitly authorizes the proposed operation. Do not treat general approval of code changes or mock tests as build authorization.
- Authorization is limited to the stated source/ref, configuration, target, build mode, and workflow event. It does not authorize a broader mode, another target, or a duplicate run.
- Before requesting authorization, disclose the actual job path and compile targets, the relevant Host Tools/Target Toolchain cache implications and possible cache-miss builds, why lower-cost checks are insufficient, and all material external side effects, including conditional package/container publication, artifact uploads, and cache mutations. Verify these against the live workflow; do not assume cache hits.
- Choose the narrowest build that proves the requirement. SDK-only authorization does not authorize full firmware, and a single-target authorization does not authorize additional targets.
- Push authorization does not authorize a real build triggered by that push. Do not push a ref if the resulting event would start an unauthorized real build; obtain build authorization first or use a non-triggering method.
- One explicit authorization may cover the described build and its disclosed side effects. Any independently gated destructive operation must be expressly included in that authorization.
- Do not use an old successful run to validate a newer commit. Retry only after identifying and correcting the failure cause; avoid duplicate runs for unchanged inputs.

## 6. Validation ladder

Run the cheapest useful check first. Escalate only when it cannot prove the required behavior.

### Level 0 — Diff and execution path

Review the complete diff and changed files. Check paths, shell, permissions, working directory, inputs/outputs, positive and negative conditions, and all callers/consumers.

For reusable workflows, treat `workflow_call.inputs` and `workflow_call.outputs` as interfaces:

- Enumerate every direct caller and trace each required value from its source through every intermediate `with:` to the final consumer. Check input types, defaults, requiredness, and output mappings.
- Evaluate each call path against its actual `needs` and `if:` conditions. A skipped resolver job provides no resolved values through its outputs; callers that pre-resolve data must forward it explicitly. Cover both resolver-run and resolver-skipped paths.
- For cache-gated orchestration, inspect cache-hit and cache-miss paths separately. A cache hit can bypass the build path and mask missing inputs in the build-on-miss path. Validate mandatory values at the reusable-workflow boundary instead of relying only on a later shell failure.

Incident example (2026-12-31): the Target Toolchain cache-hit path skipped container construction, so a missing `config_path` pass-through remained hidden. On a cache miss, the container workflow called `reusable_build.yml` after its own `determine_targets` job had been skipped because the caller had already supplied the target; the omitted intermediate input therefore reached the final configuration step as an empty value and failed at `test -f "$CONFIG_PATH"`. The regression followed removal of the old forwarding argument in [commit b7b4cc8](https://github.com/abu9/Actions-WRT/commit/b7b4cc8da78927499cd75b77243c99ad902c1afd); it was exposed by [run 53027125648](https://github.com/abu9/Actions-WRT/actions/runs/53027125648). The corrective change is recorded in [commit e003b32](https://github.com/abu9/Actions-WRT/commit/e003b32284ae05bb54cf92c23ad0409f31dcd640). Use this as a regression pattern: verify both resolver-skipped forwarding and cache-miss execution, not only the normal cache-hit path.

### Level 1 — Static checks

For workflow files, run actionlint. Prefer a GitHub-hosted runner with actionlint and ShellCheck available. The following container invocation is a previously used implementation, not a requirement to run Docker locally:

```bash
docker run --rm \
  -v "$GITHUB_WORKSPACE:/repo" \
  -w /repo \
  rhysd/actionlint:latest \
  -color -shellcheck shellcheck
```

This checks workflow syntax and embedded shell snippets. Run ShellCheck separately for standalone scripts; actionlint does not automatically lint every repository shell file. The `latest` image is not version-pinned.

### Level 2 — Focused mocks

When practical, test the actual production function or extracted workflow script.

- Put strict command stubs earlier in `PATH`; unexpected commands/arguments must fail.
- Use isolated temporary directories and clean them up.
- Assert exact files, content, paths, exit codes, and important invocations.
- Include a success case and a meaningful failure case.
- Make extraction fail if the production step is removed or materially changed.
- Keep temporary mock workflows path-filtered to their isolated test branch and relevant files. Do not add a permanent test suite or CI test path for a one-off change. Remove or let temporary validation assets expire after the change has been validated; retain only the production implementation.
- First inspect existing workflow triggers and job conditions for a safe way to validate the candidate. If none applies, use a temporary `push`-triggered workflow on an isolated `test/*` branch. Do not add a permanent test workflow or use a trigger that can start an unauthorized build or publication.
- The test workflow must explicitly check out and verify the exact production candidate SHA under test, not implicitly test its own workflow commit. Record both the candidate SHA and the workflow run's event/head SHA; do not treat them as interchangeable.
- Before pushing the test branch, inspect every workflow that could match the push event, including branch/path filters and downstream dispatches. Ensure no unauthorized build, publication, or other side effect can be triggered.
- After starting a check, wait for completion and inspect the relevant job logs. On failure, identify the first substantive error, fix the production implementation on `work/*`, synchronize the candidate to the test branch, and rerun affected checks. Do not ask the user to execute the test locally.
- If remote execution is unavailable or cannot be safely triggered, report BLOCKED or NOT RUN with the exact reason. Never use an earlier run or a different candidate SHA as proof.

A mock proves only the behavior it exercises. It does not prove upstream builds, real archive contents, container availability, or GitHub artifact upload.

### Level 3 — Routing and orchestration

For changes to build modes or job conditions:

- Check real `if:` expressions, dependencies, inputs/outputs, and container selection.
- Test the intended path and a nearby control path.
- Verify expensive jobs are skipped when required.
- Label source-text assertions as routing-contract checks, not as execution by the GitHub Actions expression engine.
- Avoid placing literal Actions expressions in a `run:` block where GitHub may interpolate them before the shell executes.

### Level 4 — Narrow integration

Use only when lower levels cannot establish correctness and the real-build authorization gate is satisfied. Choose the smallest target/build mode, inspect cache hit/miss, enumerate jobs and compile targets before dispatch, and record the actual upstream source SHA. A retry of an old run tests its old commit.

### Level 5 — Full firmware/release

Use only when explicitly requested or when the authorized deliverable requires full image/release-path acceptance. Verify the correct device/profile, images, manifests, checksums/signatures, and uploaded artifacts. SDK or Toolchain success is not firmware success.

## 7. Resource controls

Before any build:

1. Check whether mocks or static checks can prove the change.
2. Inspect Host Tools and Target Toolchain cache checks.
3. Determine whether a cache miss triggers a separate container build.
4. Account for internal Toolchain compilation even when a separate Target Toolchain container is skipped.
5. Avoid duplicate builds for the same source, config, target, and mode.
6. Do not use a full build as a generic smoke test.
7. Build a second target only when shared code makes it meaningful.
8. Do not compile a real SDK just to test artifact-copy logic.

SDK-only is not zero-compilation: internal Toolchain and SDK targets still compile. The Host Tools image is required and a cache miss may build it. Recheck the live workflow and the SDK-only reference before dispatch.

## 8. Workflow events

Before pushing, opening or updating a PR, or merging, inspect the live workflow events, branch/path filters, job conditions, and downstream dispatches for the resulting event. Apply Section 5 to any resulting real-build path. Check event-specific input overrides; an automated dispatch event may force a different build mode from a manual dispatch.

## 9. Reporting and evidence

Use these labels:

- **PASS:** the named check ran on the stated commit and succeeded.
- **FAIL:** the check ran and failed; preserve the first substantive error.
- **BLOCKED:** an explicit permission, service, or input issue prevented the check.
- **NOT RUN:** it was not attempted.

For each material check, record the production candidate branch/SHA, workflow event/head SHA when different, upstream SHA if applicable, inputs/config/target, run link/ID, result, what it proves, and what remains unverified. Do not report a mock/static PASS as build success or infer upload success from a local copy step.

## 10. Promotion and destructive operations

Before promoting to `main` or updating a remote ref outside the authorization already granted for the task, verify required checks, inspect the final diff, confirm only approved files are included, and recheck the target ref. Obtain explicit user authorization. Routine `work/*` and `test/*` updates follow Section 3; agent-documentation publication follows Section 2. Do not introduce a PR as an intermediate step unless the user explicitly asks for one.

Before force-updating a published remote ref (rewriting published history) or deleting branches, workflow runs, caches, artifacts, releases, or release assets, obtain explicit authorization. List the exact targets and preview the operation before execution. Do not rely on partial pagination. Do not clean up or rewrite history merely because it appears obsolete.

## 11. Privacy and document hygiene

- Do not commit credentials, tokens, private keys, personal data, private IPs/hostnames, home-directory paths, or raw environment dumps.
- Keep only the minimum public technical identifiers needed for reproducibility.
- Redact secrets and unrelated user/system details from logs, screenshots, issue reports, and documentation.
- Do not include personal context from conversations unless it is essential to the project and explicitly approved.

## 12. Maintenance

When workflow or upstream behavior changes, update the relevant document on `agents` with the source reference and reason. Remove obsolete facts rather than accumulating stale instructions.
