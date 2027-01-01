# Project Architecture and Maintenance

This guide records durable Actions-WRT architecture and maintenance rules. Recheck live files and the selected upstream commit before relying on implementation details.

## 1. Source of truth

Use this order when information conflicts:

1. Live workflow and scripts on the branch being changed.
2. Selected device configuration and device-specific scripts.
3. Exact upstream source commit used by the build.
4. These agent documents, as guidance and historical context.
5. The root README, which is inherited from an older generic template and is not a complete description of current behavior.

Always inspect workflow triggers, job dependencies, `if:` conditions, inputs, outputs, and container selection. Do not infer execution from YAML presence alone.

## 2. Repository responsibilities

| Area | Responsibility |
|---|---|
| `.github/workflows/build.yml` | Events, user inputs, job orchestration, container selection |
| `.github/workflows/determine-targets.yml` | Source/config validation, repository/ref and target resolution |
| `.github/workflows/fingerprint.yml` | Host Tools and Target Toolchain fingerprints |
| `.github/workflows/push-containers.yml` | Container lookup, build, and publication |
| `.github/workflows/reusable_build_tools.yml` | Host Tools build |
| `.github/workflows/reusable_build.yml` | Main upstream build paths |
| `.github/dockerfiles/` | Published build-container definitions |
| `devices/<device>/` | Device configs and optional DIY scripts |
| Root DIY scripts | Dispatch to device-specific scripts |
| `scripts/diy-common.sh` | Helpers shared by multiple device scripts |
| `patchs/` | Existing patch directory; do not rename as incidental cleanup |

Keep existing responsibilities clear. Do not duplicate source/config resolution or introduce abstractions without a demonstrated need.

## 3. Upstream source policy

The source input uses `owner/repository@branch`. The current workflow validates it against an allowlist; adding a source or branch requires updating that validation and checking device compatibility.

- Preserve branch tracking by default. Do not silently pin a moving upstream branch to a commit.
- Use `source_commit` only when explicitly requested for reproducibility, regression testing, or historical builds.
- Record the resolved upstream SHA for every build. A branch name alone does not identify the built source.
- Do not change upstream, branch, feed, or pinning policy as incidental cleanup.
- Check source-dependent conditions in device scripts and package availability on the selected branch.

## 4. Device configuration and routing

A configuration is usable only when all required layers agree:

- `config_name` mapping and source-compatibility checks in `determine-targets.yml`;
- the matching file under `devices/<device>/`;
- root DIY dispatchers, if the device needs customization;
- required device scripts, patches, and package sources.

When adding or renaming a device/config, inspect and test valid mappings, invalid names, and mismatched source/config pairs. Keep device-specific package, menu, network, patch, and dependency changes scoped to that device unless broader behavior is explicitly intended.

## 5. DIY script lifecycle

For the current full and SDK paths, the relevant sequence is:

1. root `diy-part1.sh` dispatches the device's pre-feed script;
2. upstream feeds are updated and installed;
3. intervening build preparation runs;
4. root `diy-part2.sh` dispatches the post-feed script;
5. the selected configuration is applied and the build continues.

Recheck the live workflow conditions and order before changing this sequence. Do not assume DIY scripts run in a standalone Toolchain-only path.

Use pre-feed scripts for registering custom feeds and preparing/cloning feed sources. Use post-feed scripts for changes that require installed feed content, such as selecting a custom package, patching feed Makefiles, adjusting LuCI dependencies, or changing menu paths.

Keep root scripts as dispatchers and device behavior under `devices/<device>/`. Keep shared helpers in `scripts/diy-common.sh` only when more than one device needs them. Preserve existing script organization; do not rewrite a whole script to make a one-package change.

## 6. Feeds and package sources

Register local feeds through `feeds.conf.default`, then verify the package selected after feed installation.

- A successful clone does not prove that the intended package was selected.
- Check package names, feed priority, feed install results, final Kconfig symbols, and package Makefiles.
- When replacing an upstream feed package, explicitly verify the intended uninstall/install source.
- Treat LuCI frontends and their daemons/backends separately. Removing `LUCI_DEPENDS` can remove a runtime requirement as well as an unwanted build dependency.
- If source builds are required, use the feed/build system; do not substitute release binaries without approval.
- Check compatibility with the selected upstream branch before changing package sources or versions.

## 7. Configurations and patches

- Treat each device `.conf` as an intentional build input. Preserve unrelated package and Kconfig selections.
- Prefer targeted edits over regenerating an entire configuration.
- After `make defconfig`, inspect the final `.config`; requested symbols may be removed by dependency resolution.
- Apply patches only to the intended source/version. Check whether a patch is already applied and whether it is safe to reapply.
- Do not apply a source-specific patch to every upstream without checking its purpose and applicability.

## 8. Build products, caches, and artifacts

Keep these concepts distinct:

- **Host Tools:** generic host utilities and build dependencies.
- **Target Toolchain:** a target-specific reusable container and its fingerprint.
- **Internal Toolchain:** toolchain work performed inside the upstream build tree; disabling a separate Target Toolchain container does not remove all toolchain compilation.
- **SDK:** a build output with its own prerequisites and artifact handling; SDK-only still performs real compilation.
- **Firmware:** package/rootfs/image installation and final device images.

Before changing cache behavior, inspect fingerprint inputs, build recipes, image tags, and restore fallbacks. Confirm that changed build inputs invalidate the intended cache. A cache hit means a matching artifact was reused; it does not prove the current workflow logic is correct.

Prefer upstream build targets and official artifact/manifest outputs where they meet the requirement. Do not invent a parallel manifest or packaging process without first checking the upstream Buildbot and Makefile implementation.

See the SDK-only reference for its specific target sequence and LLVM-BPF notes.

## 9. Git history and branch roles

- Prefer small, coherent commits with descriptive messages.
- Do not mechanically squash unrelated history just to reduce commit count. Preserve meaningful milestones and intent.
- For requested history cleanup, inspect the full requested range, propose which commits remain distinct, and obtain authorization before rewriting refs.
- A backup ref does not replace authorization. After an authorized rewrite, verify refs, tree contents, and semantic coverage.
- Preserve the user's requested merge method. Do not infer permission to force-push, reset, delete branches, or remove runs/artifacts.

| Branch | Intended content |
|---|---|
| `main` | Production baseline: workflows, scripts, device configs, and patches approved for use |
| `work/<purpose>` | One focused production change, including durable regression tests that should remain with and protect the implementation |
| `test/<purpose>-YYYYMMDD` | Optional isolated validation branch containing the exact work candidate plus temporary fixtures, mock workflows, or experimental validation assets |
| `agents` | Agent instructions and durable project references only |

Normal feature flow:

1. Create one focused work branch from the current `main` baseline and record that baseline SHA.
2. Implement the production change and its durable regression tests on work. A test file belongs on work when it provides ongoing coverage for the shipped behavior; do not create a separate branch merely because a change includes tests.
3. Create a test branch only when validation needs isolation—for example, temporary fixtures, a mock workflow with branch-specific triggers or permissions, an alternate implementation, or a separate validation job graph. Base it on the exact work commit being tested, then add only the test-specific assets.
4. If the work implementation changes while the isolated test branch is still in use, synchronize the updated work commit into test without discarding its test-only assets, then rerun the affected checks. Make production fixes on work, not only on test.
5. Promote the approved work change, including its durable regression tests, to main. Never promote temporary test-only assets or merge the test branch wholesale.

A test branch is an optional validation environment, not the default home for tests. The distinction is whether an asset is part of the durable regression coverage for the implementation or exists only to support an isolated validation run.

## 10. Operator commands and information handling

- State the target shell for commands; do not mix PowerShell and Bash syntax.
- Check installed `gh` command help and actual CLI support before using flags.
- For deletion or other destructive actions, list exact targets first, provide a preview/dry-run, require an explicit execution option, and handle pagination.
- Use strict error handling and check exit codes. Empty output is not proof of success.
- Never provide an unverified destructive script.
- Do not store credentials, access tokens, private keys, personal data, private IPs/hostnames, home-directory paths, or unredacted logs in these documents.
- Include only public project identifiers and the minimum technical evidence needed to reproduce a finding. Redact secrets and unrelated environment details.

## 11. Documentation maintenance

Keep stable rules here, test requirements in the Change and Testing Policy, and detailed build findings in the relevant technical reference. Mark historical facts as historical, recheck current behavior, and remove obsolete guidance. Do not store temporary task notes or speculative assumptions.

## 12. Host Tools prebuild, trigger scope, and cache inputs

Keep the upstream trigger scope, the Host Tools build configuration, and the downstream build's on-demand tool compilation distinct.

### Official OpenWrt behavior

- The upstream [`openwrt/openwrt/.github/workflows/push-containers.yml`](https://github.com/openwrt/openwrt/blob/main/.github/workflows/push-containers.yml) refreshes the prebuilt Tools container when these paths change: `include/version.mk`, `include/cmake.mk`, `tools/**`, `.github/workflows/push-containers.yml`, and `toolchain/**` (for non-`master` branches).
- The separate [`tools.yml`](https://github.com/openwrt/openwrt/blob/main/.github/workflows/tools.yml) validation workflow watches `include/**`, `tools/**`, and itself. Do not confuse its validation trigger with the prebuilt-container publication trigger.
- The official shared [`reusable_build-tools.yml`](https://github.com/openwrt/actions-shared-workflows/blob/main/.github/workflows/reusable_build-tools.yml) sets `CONFIG_DEVEL=y`, `CONFIG_AUTOREMOVE=y`, `CONFIG_CCACHE=y`, and `CONFIG_BUILD_ALL_HOST_TOOLS=y`, then runs `make tools/install`.
- Upstream [`config/Config-devel.in`](https://github.com/openwrt/openwrt/blob/main/config/Config-devel.in) explains that `CONFIG_BUILD_ALL_HOST_TOOLS` builds tools even when they are not currently needed, for a universal precompiled Host Tools archive to use in another buildroot.

### Actions-WRT policy

- Keep `toolchain/**` in the Host Tools upstream fingerprint file scope. It is part of the official prebuilt-container refresh scope. Do not remove it merely because an individual Toolchain patch is not a direct input to `make tools/install`.
- Do not treat the official path trigger list as a complete list of local build inputs. The fingerprint must represent the effective Host Tools build configuration and compile recipe, buildworker image/platform, and local runtime Dockerfile. Include inputs that can affect the built Host Tools or their required runtime environment; do not include cache-tuning settings merely because they are written into `ccache.conf`. Prefer explicit content-affecting values over hashing an entire workflow, which would invalidate the cache for unrelated edits.
- The current Actions-WRT choice is to leave `CONFIG_BUILD_ALL_HOST_TOOLS` unset. This is an intentional lean-archive trade-off, not parity with the official universal archive. The downstream build compiles missing tools selected by its actual configuration: regular builds run `make tools/install`; SDK-only skips that standalone step but `make toolchain/install` has a `tools/compile` dependency. This defers some Host Tools compilation to downstream jobs and can repeat work across builds. Enabling `CONFIG_BUILD_ALL_HOST_TOOLS` would move that work into the shared prebuild, improve completeness/reuse across buildroots, and increase the prebuilt tree and potentially every SDK archive that includes `staging_dir/host`.
- Keep the selected `CONFIG_BUILD_ALL_HOST_TOOLS` state explicit in the fingerprint recipe (including its unset state). A future change to this choice must invalidate the Host Tools fingerprint.
- In the Host Tools prebuild, leave `max_size` unspecified in `staging_dir/host/etc/ccache.conf`; this matches the official shared Host Tools build workflow, which does not set one. This is a ccache capacity policy, not a change to the OpenWrt build targets or compiler invocation.
- The official shared downstream `reusable_build.yml` sets `max_size=2G` for `ccache_type=kernel` and `max_size=8G` for `ccache_type=packages`. Actions-WRT deliberately leaves `max_size` unspecified in its normal firmware/SDK ccache step as well. This is a local policy choice that differs from the official downstream limits; ccache's own default behavior applies and may depend on the installed ccache version. Do not describe this as equivalent to the official 2G/8G limits.
- Do not add ccache capacity or cache-hit behavior settings from `ccache.conf` to Host Tools or Toolchain fingerprints when the actual build targets, compiler selection, compiler arguments, and build inputs remain unchanged. Such settings govern cache operation, not the compilation recipe. The Toolchain fingerprint already incorporates `host_tools_fingerprint`; it does not need a duplicate ccache entry.

As of [main commit](https://github.com/abu9/Actions-WRT/commit/ef2a914da37f8b0b154ab3394ccfeccc1a122751), neither `reusable_build_tools.yml` nor `reusable_build.yml` writes an explicit `max_size` setting. The Host Tools fingerprint tracks build configuration and compile-recipe inputs, not ccache capacity/cache-tuning options. The Toolchain fingerprint inherits the Host Tools fingerprint through `host_tools_fingerprint`.

References for the downstream dependency and SDK contents:

- OpenWrt top-level [`Makefile`](https://github.com/openwrt/openwrt/blob/main/Makefile): the Toolchain compile stamp depends on the Tools compile stamp.
- The selected upstream [`target/sdk/Makefile`](https://github.com/openwrt/openwrt/blob/main/target/sdk/Makefile) includes `staging_dir/host` in the SDK directory set.
- Historical Actions-WRT [Run #52832251910](https://github.com/abu9/Actions-WRT/actions/runs/52832251910) showed `tools/compile` executing during the SDK-only internal Toolchain path. Recheck the live workflow and exact upstream revision for future builds.
