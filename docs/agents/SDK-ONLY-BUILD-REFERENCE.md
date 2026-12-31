# SDK-only Build Reference

This document covers the SDK-only execution path and its acceptance criteria. The live workflow and the exact resolved upstream source are authoritative; recheck both before every run. Build authorization and general test-cost policy are defined in the Change and Testing Policy.

## 1. Inputs and execution boundary

The previously reviewed manual input combination was:

```text
build_sdk=true
build_full=false
build_toolchain=false
build_kernel=false
use_ccache_cache=true
```

These are historical values for an SDK-only run, not workflow defaults. Confirm current input names and conditions in the live workflow.

| Component or stage | SDK-only behavior |
|---|---|
| Separate Target Toolchain fingerprint/container | Skipped when `build_toolchain=false` |
| Host Tools image | Required; a cache miss may build it |
| Reused Host Tools tree | Prepared for the SDK |
| Reusable-build `tools/install` step | Skipped |
| Internal `toolchain/install` | Runs; performs real compilation |
| SDK compile targets | `target/compile`, then `target/sdk/compile` |
| Full package/rootfs/firmware path | Skipped |
| SDK artifact preparation/upload | Runs |

Important distinctions:

- `build_toolchain=false` skips the separate Target Toolchain container path; it does not disable internal Toolchain dependencies.
- SDK-only reduces the build scope but does not eliminate compilation or all resource use.
- Never assume a cache hit. Inspect the actual job graph and cache result; a Host Tools cache miss can trigger a separate container build.

## 2. SDK compile targets

The reviewed SDK-only loop used:

```bash
for target in target/compile target/sdk/compile; do
    make "$target" -j"$(nproc)" BUILD_LOG=1
done
```

Do not replace these with `target/install`, `target/sdk/install`, or a generic full build without reviewing the exact upstream dependency graph. In the reviewed ZWRT snapshot, SDK install depended on Linux install and could enter image/rootfs installation paths. Recheck the selected upstream Makefiles before changing the target sequence.

## 3. Artifact handling

Runs [#540](https://github.com/abu9/Actions-WRT/actions/runs/52991749348) and [#541](https://github.com/abu9/Actions-WRT/actions/runs/52994368605) generated SDK archives but failed during artifact preparation. The implementation incorrectly assumed buildinfo lived under `bin/`; it also ran Git/buildinfo operations as root against files owned by `buildbot`, causing Git's dubious-ownership protection to fail.

The production fix in [`reusable_build.yml`](https://github.com/abu9/Actions-WRT/blob/main/.github/workflows/reusable_build.yml):

- runs the artifact step and buildinfo generation as `buildbot`;
- obtains the output directory from `make --no-print-directory -s val.BIN_DIR`, not a hard-coded path;
- selects exactly one SDK archive, copies it, and validates it with `zstd -t`;
- generates and requires non-empty `config.buildinfo`, `version.buildinfo`, and `feeds.buildinfo`.

The fix was recorded in [commit 07fdd917](https://github.com/abu9/Actions-WRT/commit/07fdd91735df7c37ec7353d45547cf12dc4d7634). Inspect the live file; do not rely on this historical SHA or revert to a root shell/hard-coded output path.

The test-only mock workflow's [Run #5](https://github.com/abu9/Actions-WRT/actions/runs/53003101291) passed actionlint/ShellCheck, SDK route-contract checks, and mocked execution of the production artifact step, including a missing-buildinfo failure case. This is mock evidence only: it does not prove a real SDK compile, actual archive contents, cache behavior, buildbot ownership on a runner, or GitHub artifact upload.

## 4. mcfast / LLVM-BPF

Previous ZWRT and ImmortalWrt runs showed `CONFIG_PACKAGE_mcfast`, `CONFIG_SDK_LLVM_BPF`, `CONFIG_NEED_BPF_TOOLCHAIN`, and `CONFIG_USE_LLVM_BUILD` enabled. Their logs showed `tools/llvm-bpf compile` in the internal Toolchain dependency path, and the reviewed SDK Makefile included the Host Tools staging tree in the main SDK archive.

This supports—but does not guarantee for a different source revision—that the main SDK contains the LLVM-BPF host tools needed by mcfast. For each acceptance run, verify the resolved Kconfig and inspect the resulting SDK contents.

The separate `llvm-bpf-<version>.<os>-<arch>.tar.zst` release sidecar is a different output and is not built by the current SDK-only target sequence. Do not add a duplicate sidecar unless a real consumer requires it.

## 5. Real SDK acceptance

Use the [Build WRT workflow](https://github.com/abu9/Actions-WRT/actions/workflows/build.yml) with the verified manual `workflow_dispatch` path. The Change and Testing Policy's real-build authorization gate applies; this reference does not independently authorize a build.

For the previously investigated SK-D840N ZWRT case, the historical inputs were:

| Input | Value |
|---|---|
| `source_branch` | `fxfall/ZWRT@master` |
| `source_commit` | Empty; record the resolved SHA |
| `config_name` | `sk-d840n-zwrt.conf` |
| `build_sdk` | `true` |
| `build_full` | `false` |
| `build_toolchain` | `false` |
| `build_kernel` | `false` |
| `use_ccache_cache` | `true` |

These are reference values, not defaults. Confirm the user's requested target and the live workflow inputs before dispatch. Do not use `repository_dispatch` for SDK-only unless its current behavior has been verified to preserve that mode.

Accept the SDK only when all of the following are true:

1. The Actions-WRT commit, resolved upstream SHA, target/config, and submitted inputs are recorded.
2. The actual job graph confirms the intended SDK-only path; cache results and any container builds are recorded.
3. The expected compile targets ran, and no unintended full firmware/rootfs path ran.
4. The SDK archive exists and passes `zstd -t`.
5. `config.buildinfo`, `version.buildinfo`, and `feeds.buildinfo` exist and are non-empty.
6. GitHub artifact upload succeeded.
7. For mcfast, required LLVM-BPF configuration and SDK contents are verified.

SDK or Toolchain success alone is not firmware acceptance. Record only the run link, source SHAs, config/inputs, outcome, and artifact list needed for reproducibility.

## 6. Live source references

Inspect the current project workflows before acting:

- [`build.yml`](https://github.com/abu9/Actions-WRT/blob/main/.github/workflows/build.yml)
- [`determine-targets.yml`](https://github.com/abu9/Actions-WRT/blob/main/.github/workflows/determine-targets.yml)
- [`fingerprint.yml`](https://github.com/abu9/Actions-WRT/blob/main/.github/workflows/fingerprint.yml)
- [`push-containers.yml`](https://github.com/abu9/Actions-WRT/blob/main/.github/workflows/push-containers.yml)
- [`reusable_build.yml`](https://github.com/abu9/Actions-WRT/blob/main/.github/workflows/reusable_build.yml)
- [`reusable_build_tools.yml`](https://github.com/abu9/Actions-WRT/blob/main/.github/workflows/reusable_build_tools.yml)

Official build-system references:

- [OpenWrt Buildbot Phase 1](https://github.com/openwrt/buildbot/blob/main/phase1/master.cfg)
- [OpenWrt Buildbot Phase 2](https://github.com/openwrt/buildbot/blob/main/phase2/master.cfg)

Historical ZWRT source snapshot used in the original target-dependency review: [commit 653a2ab](https://github.com/fxfall/ZWRT/commit/653a2ab724e387fee4ed9d90ca6a61c49d3ccbf3). Resolve the actual upstream source SHA for every new run.

## 7. Host Tools completeness and SDK-only compilation

The Actions-WRT Host Tools prebuild intentionally leaves `CONFIG_BUILD_ALL_HOST_TOOLS` unset. Do not silently enable it as a generic “completeness” fix.

- Official OpenWrt sets `CONFIG_BUILD_ALL_HOST_TOOLS=y` in its shared Host Tools prebuild because that workflow produces a universal precompiled Host Tools archive for use in another buildroot. This is the upstream universal-archive policy, not a requirement for every downstream build to succeed.
- With the Actions-WRT lean-archive choice, missing Host Tools are built on demand from the selected build configuration. Regular builds run `make tools/install`. SDK-only skips that standalone step, but it still runs `make toolchain/install`; the upstream top-level Makefile makes the Toolchain compile stamp depend on the Tools compile stamp, so `tools/compile` runs as a dependency.
- This behavior was observed in [Run #52832251910](https://github.com/abu9/Actions-WRT/actions/runs/52832251910), where the SDK-only internal Toolchain path logged `make tools/compile` and compiled additional selected host utilities. Treat this as evidence for that source/config/run only; verify the exact upstream Makefile and logs for future changes.
- Leaving `CONFIG_BUILD_ALL_HOST_TOOLS` unset keeps unselected host utilities out of the shared prebuild and can keep the SDK's included `staging_dir/host` tree smaller. The trade-off is deferred Host Tools compilation in downstream jobs, potentially repeated across target builds. Enabling it moves that work into the shared prebuild and improves reuse, but increases prebuild work and can enlarge each SDK artifact because the SDK Makefile includes the Host Tools staging tree.
- Do not add ccache capacity or cache-hit behavior settings from `ccache.conf` to Host Tools or Toolchain fingerprints when the actual build targets, compiler selection, compiler arguments, and build inputs remain unchanged. These settings govern cache operation, not the OpenWrt compilation recipe.

### Host Tools ccache versus downstream build ccache

- In the Host Tools prebuild, leave `max_size` unspecified in `staging_dir/host/etc/ccache.conf`; this matches the official shared Host Tools build workflow. This does not change the actual compilation targets or compiler invocation.
- The official shared `reusable_build.yml` sets `max_size=2G` for kernel ccache and `max_size=8G` for package ccache. Actions-WRT deliberately leaves `max_size` unspecified in the normal firmware/SDK ccache step too. This is a local divergence from the official downstream limits; ccache's own default behavior applies and may depend on the installed version.
- Keep Host Tools fingerprints synchronized with build-affecting configuration and compile-recipe inputs. Do not update either fingerprint solely for ccache capacity or cache-tuning changes. The Toolchain fingerprint already incorporates the Host Tools fingerprint. Current main behavior: [commit](https://github.com/abu9/Actions-WRT/commit/ef2a914da37f8b0b154ab3394ccfeccc1a122751).
