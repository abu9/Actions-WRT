# Agent Instructions for Actions-WRT

Read this file before changing the repository. The detailed guidance is maintained on the documentation-only `agents` branch.

## Documentation

- [Project Architecture and Maintenance](https://github.com/abu9/Actions-WRT/blob/agents/docs/agents/PROJECT-ARCHITECTURE-AND-MAINTENANCE.md)
- [Change and Testing Policy](https://github.com/abu9/Actions-WRT/blob/agents/docs/agents/CHANGE-AND-TESTING-POLICY.md)
- [SDK-only Build Reference](https://github.com/abu9/Actions-WRT/blob/agents/docs/agents/SDK-ONLY-BUILD-REFERENCE.md)

The `agents` branch contains documentation only. Do not merge it wholesale into `main`. When working from another branch, retrieve the documents from the links above; they may not exist in the current checkout.

## Project map

Actions-WRT orchestrates OpenWrt, ImmortalWrt, and ZWRT builds through GitHub Actions.

- `.github/workflows/build.yml`: user-facing inputs, events, and job orchestration.
- `.github/workflows/determine-targets.yml`: source/config validation and target resolution.
- `.github/workflows/fingerprint.yml`: Host Tools and Target Toolchain fingerprints.
- `.github/workflows/push-containers.yml`: container reuse, build, and publication.
- `.github/workflows/reusable_build*.yml`: build implementation.
- `devices/`: device configurations and device-specific scripts.
- Root `diy-part1.sh` and `diy-part2.sh`: device-script dispatchers.
- `scripts/diy-common.sh`: shared DIY helpers.

Read the actual caller, conditions, inputs, outputs, and upstream Makefiles. A filename or YAML step alone does not prove that an operation runs.

## Mandatory rules

1. **Inspect first.** Check live branch/HEAD, relevant files, call paths, configuration, and failure logs before editing.
2. **Use evidence.** Prefer official documentation and the exact upstream source revision. Separate verified facts from inference and unknowns.
3. **Make minimal changes.** Preserve existing architecture and user-selected source, package, configuration, cache, and release behavior.
4. **Use task-scoped branches and authorization.** An explicit implementation task covers routine commits, updates, and low-cost validation on its focused `work/*` branch; use a `test/*` branch only when an isolated validation environment is genuinely needed. Keep production implementation on `work/*`; keep per-change temporary validation assets off production branches (use `test/*` when an isolated branch is needed), and agent documentation on `agents`. A review or plan request alone does not authorize implementation. Updating `main` requires separate final confirmation after review. Force-push/history rewrite, deletion of branches/runs/caches/artifacts, real-build dispatch, and PR creation require separate explicit authorization; create PRs only when asked.
5. **Promote selectively.** Never merge a test or documentation branch wholesale into `main`. Promote only approved production changes.
6. **Protect history and resources.** Do not force-push, reset, delete branches/runs/caches, or start expensive builds without explicit authorization for the operation.
7. **Verify before claiming.** State the exact commit and checks performed. Static or mock PASS is not a real compile or release PASS.
8. **Be transparent about tools.** Never claim a dispatch, merge, or inspection succeeded without a successful operation result.
9. **Protect information.** Do not add credentials, tokens, private keys, personal data, private network details, or unredacted environment output to repository documentation, issues, or logs.
10. **Maintain coherent commit history.** Finish the approved changes belonging to a coherent change set before committing. Do not create a commit per file, tool call, API operation, or edit. Use one commit for a cohesive multi-file change when appropriate. Multiple commits are valid for independent changes, meaningful milestones, separately reviewable units, or when the user requests them. Do not impose a fixed commit-count target on any branch, including `agents`, and do not combine unrelated work merely to reduce the count. If commits accumulate unusually quickly (for example, dozens within a short period), pause further writes and audit the commit graph, messages, changed-file overlap, and write method. Determine whether the growth reflects accidental per-file/per-operation commits or genuinely distinct work; correct the process and consolidate only related fragments. Preserve meaningful independent commits. Obtain explicit authorization before rewriting published history.

For architecture and maintenance rules, read the Project Architecture guide. For validation and promotion, read the Change and Testing Policy. For SDK-specific behavior, read the SDK-only Build Reference.
