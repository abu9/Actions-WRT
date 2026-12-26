require "yaml"
require "open3"
require "tmpdir"

ROOT = Dir.pwd
build = YAML.load_file(".github/workflows/build.yml")
publisher = YAML.load_file(".github/workflows/push-containers.yml")
reusable = YAML.load_file(".github/workflows/reusable_build.yml")

def fail!(message)
  warn "FAIL: #{message}"
  exit 1
end

def probe_script(workflow, job)
  steps = workflow.fetch("jobs").fetch(job).fetch("steps")
  step = steps.find { |item| item["id"] == "check" }
  fail!("missing #{job}.steps[id=check]") unless step && step["run"]
  step["run"]
end

def run_case(script, sequence:, network_fail: false)
  Dir.mktmpdir("ghcr-probe-test") do |dir|
    mock = File.join(dir, "mock-curl.sh")
    output = File.join(dir, "github-output")
    index = File.join(dir, "index")
    File.write(output, "")
    File.write(index, "0")
    File.write(mock, <<~BASH)
      curl() {
        if [[ "$*" == *"https://ghcr.io/token"* ]]; then
          printf '{"token":"mock-token"}'
          return 0
        fi
        if [[ "${MOCK_NETWORK_FAIL:-false}" == "true" ]]; then
          return 7
        fi
        local i
        i="$(cat "$MOCK_INDEX_FILE")"
        IFS=',' read -r -a statuses <<< "$MOCK_SEQUENCE"
        if (( i >= ${#statuses[@]} )); then i=$(("${#statuses[@]}" - 1)); fi
        printf '%s' "${statuses[$i]}"
        printf '%s' "$((i + 1))" > "$MOCK_INDEX_FILE"
      }
      sleep() { :; }
      export -f curl sleep
    BASH
    env = {
      "MOCK_CURL" => mock,
      "MOCK_INDEX_FILE" => index,
      "MOCK_SEQUENCE" => sequence,
      "MOCK_NETWORK_FAIL" => network_fail.to_s,
      "PROBE_SCRIPT" => script,
      "GITHUB_OUTPUT" => output,
      "GITHUB_TOKEN" => "mock-token",
      "GITHUB_ACTOR" => "validation-bot",
      "OWNER" => "abu9",
      "AUTHOR" => "immortalwrt",
      "REPO_BRANCH" => "openwrt-25.12",
      "EXPECTED_FINGERPRINT" => "a" * 64,
      "TARGET" => "mediatek",
      "SUBTARGET" => "filogic",
      "FINGERPRINT" => "b" * 64
    }
    stdout, stderr, status = Open3.capture3(
      env,
      "bash",
      "-c",
      'source "$MOCK_CURL"; bash -euo pipefail -c \'eval "$PROBE_SCRIPT"\''
    )
    [status.success?, File.read(output), stdout + stderr]
  end
end

cases = [
  ["HIT", "200", false, 0],
  ["MISS", "404", false, 0],
  ["transient 5xx then HIT", "503,200", false, 0],
  ["401 unauthorized", "401", false, 1],
  ["403 forbidden", "403", false, 1],
  ["429 exhausted", "429,429,429,429,429", false, 1],
  ["5xx exhausted", "500,500,500,500,500", false, 1],
  ["unexpected redirect", "302", false, 1],
  ["network failure", "200", true, 1]
]

{
  "check_tools_container" => {
    "HIT" => "tools_required=false",
    "MISS" => "tools_required=true"
  },
  "check_toolchain_container" => {
    "HIT" => "use_toolchain=true",
    "MISS" => "use_toolchain=false"
  }
}.each do |job, expected|
  script = probe_script(build, job)
  cases.each do |name, sequence, network_fail, expected_exit|
    ok, output, detail = run_case(script, sequence: sequence, network_fail: network_fail)
    fail!("#{job}: #{name}: unexpected exit status (#{detail})") unless ok == (expected_exit == 0)
    if expected.key?(name)
      fail!("#{job}: #{name}: output did not contain #{expected[name]}") unless output.include?(expected[name])
    end
    puts "PASS #{job}: #{name}"
  end
end

host_probe = probe_script(build, "check_tools_container")
target_probe = probe_script(build, "check_toolchain_container")
[
  [host_probe, 'scope=repository:$OWNER_LC/tools:pull'],
  [target_probe, 'scope=repository:$OWNER_LC/toolchain:pull']
].each do |script, scope|
  fail!("probe is missing scoped GHCR pull token request: #{scope}") unless script.include?(scope)
  fail!("probe is missing registry manifest Accept header") unless
    script.include?('application/vnd.oci.image.index.v1+json')
  fail!("probe is missing GITHUB_ACTOR/GITHUB_TOKEN basic auth") unless
    script.include?('--user "$GITHUB_ACTOR:$GITHUB_TOKEN"')
end
fail!("legacy raw Base64 bearer token remains in cache workflows") if
  build.fetch("jobs").values.any? { |job| job.dig("steps")&.any? { |step| step["run"]&.include?("base64 -w0") } } ||
  publisher.fetch("jobs").values.any? { |job| job.dig("steps")&.any? { |step| step["run"]&.include?("base64 -w0") } }

build_call = build.fetch("jobs").fetch("build_target_toolchain_container")
build_inputs = build_call.fetch("with")
fp_inputs = build.fetch("jobs").fetch("toolchain_fingerprint").fetch("with")
fw_inputs = build.fetch("jobs").fetch("build_firmware").fetch("with")
fail!("caller does not enable target Toolchain build") unless build_inputs["build_toolchain"] == true
fail!("ccache expression differs between fingerprint and publisher") unless
  build_inputs["use_ccache_cache"] == fp_inputs["use_ccache_cache"]
fail!("firmware does not consume published Toolchain image output") unless
  fw_inputs["container_image"].include?("needs.build_target_toolchain_container.outputs.toolchain_image")
fail!("firmware still forces internal Toolchain build after successful publish") unless
  fw_inputs["build_toolchain"].include?("needs.build_target_toolchain_container.result != 'success'")

caller_permissions = build_call.fetch("permissions")
push_permissions = publisher.fetch("jobs").fetch("push-target-toolchain").fetch("permissions")
fail!("caller does not grant packages: write to publisher workflow") unless caller_permissions["packages"] == "write"
fail!("publisher job does not grant packages: write") unless push_permissions["packages"] == "write"

publisher_build = publisher.fetch("jobs").fetch("build-target-toolchain").fetch("with")
fail!("publisher does not export external Toolchain archive") unless
  publisher_build["build_external_toolchain"] == true &&
  publisher_build["upload_external_toolchain"] == true
trigger_key = publisher.key?("on") ? "on" : true
fail!("publisher output does not expose image reference") unless
  publisher.fetch(trigger_key).fetch("workflow_call").fetch("outputs").key?("toolchain_image")

puts "PASS static workflow hand-off and Toolchain archive contract"
