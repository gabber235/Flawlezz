//! Real runs in real VMs: what a learner's program can and cannot do.
//!
//! Needs the guest program (`FLAWLEZZ_SANDBOX_GUEST`, set by devenv; built by
//! `sandbox-build`) and a computer that can run VMs. Without the guest these tests say so and
//! pass, so a plain `cargo test` stays usable anywhere. A machine that has the guest but cannot
//! run VMs (a CI runner that is itself a VM without nested virtualization) names why in
//! `FLAWLEZZ_SANDBOX_NO_VM`, and the tests skip with that reason instead of failing.

#![cfg(test)]

use serde_json::{Value, json};
use std::io::Write;
use std::path::PathBuf;
use std::process::{Command, Stdio};
use std::sync::OnceLock;

const IMAGE: &str = "alpine:3.20";

/// The sandbox binary, signed for the hypervisor on the Mac; `None` when VM runs cannot happen.
fn sandbox() -> Option<&'static PathBuf> {
    static READY: OnceLock<Option<PathBuf>> = OnceLock::new();
    READY
        .get_or_init(|| {
            if let Some(reason) = std::env::var_os("FLAWLEZZ_SANDBOX_NO_VM") {
                eprintln!("skipping VM runs: {}", reason.to_string_lossy());
                return None;
            }
            if std::env::var_os("FLAWLEZZ_SANDBOX_GUEST").is_none() {
                eprintln!(
                    "skipping VM runs: FLAWLEZZ_SANDBOX_GUEST is not set (run `check` in devenv)"
                );
                return None;
            }
            let binary = PathBuf::from(env!("CARGO_BIN_EXE_flawlezz-sandbox"));
            if cfg!(target_os = "macos") {
                let entitlements = concat!(env!("CARGO_MANIFEST_DIR"), "/entitlements.plist");
                let signed = Command::new("codesign")
                    .args(["--sign", "-", "--force", "--entitlements", entitlements])
                    .arg(&binary)
                    .output()
                    .expect("codesign runs");
                assert!(
                    signed.status.success(),
                    "signing: {}",
                    String::from_utf8_lossy(&signed.stderr)
                );
            }
            let probe = call(&binary, &["probe"], None);
            assert_eq!(
                probe["available"], true,
                "the guest is given, so this computer must run VMs: {probe}"
            );
            // Once, before the tests run side by side, so they do not each ask the registry.
            let pulled = call(&binary, &["pull", IMAGE, "--store", &store()], None);
            assert!(pulled.get("error").is_none(), "pulling {IMAGE}: {pulled}");
            Some(binary)
        })
        .as_ref()
}

/// Outside the repository: an unpacked image holds absolute links (`/bin/sh -> /bin/busybox`)
/// that lead tools walking the repository, like `bun test`, out into the host. In the user's
/// cache folder, so it outlives the run and the image is pulled once: Docker Hub limits
/// anonymous pulls per address, and CI runners share theirs (CI keeps this folder).
fn store() -> String {
    std::env::var_os("HOME")
        .map_or_else(std::env::temp_dir, |home| {
            PathBuf::from(home).join(".cache")
        })
        .join("flawlezz-sandbox-tests")
        .to_string_lossy()
        .into_owned()
}

fn call(binary: &PathBuf, args: &[&str], stdin: Option<&Value>) -> Value {
    let mut child = Command::new(binary)
        .args(args)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .expect("the sandbox starts");
    let mut input = child.stdin.take().unwrap();
    if let Some(request) = stdin {
        input.write_all(request.to_string().as_bytes()).unwrap();
    }
    drop(input);
    let output = child.wait_with_output().unwrap();
    serde_json::from_slice(&output.stdout)
        .unwrap_or_else(|_| panic!("not JSON: {}", String::from_utf8_lossy(&output.stdout)))
}

/// Runs a shell script in the image and returns the outcome.
fn sh(script: &str, limits: Value) -> Option<Value> {
    let binary = sandbox()?;
    let store = store();
    let request = json!({ "image": IMAGE, "files": { "main.sh": script }, "command": ["sh", "main.sh"], "limits": limits });
    let outcome = call(binary, &["run", "--store", &store], Some(&request));
    assert!(outcome.get("error").is_none(), "{outcome}");
    Some(outcome)
}

#[test]
fn a_program_runs_as_the_learner_in_its_folder_and_its_output_and_exit_come_back() {
    let Some(outcome) = sh("id -u; pwd; ls; echo oops >&2; exit 3", json!({})) else {
        return;
    };
    assert_eq!(outcome["stdout"], "65534\n/work\nmain.sh\n");
    assert_eq!(outcome["stderr"], "oops\n");
    assert_eq!(outcome["exit"], 3);
    assert_eq!(outcome["timedOut"], false);
}

#[test]
fn a_program_that_runs_too_long_is_stopped_at_its_limit() {
    let Some(outcome) = sh("echo started; sleep 30", json!({ "seconds": 1 })) else {
        return;
    };
    assert_eq!(outcome["timedOut"], true);
    assert_eq!(outcome["exit"], Value::Null);
    assert_eq!(outcome["stdout"], "started\n");
    assert!(outcome["millis"].as_u64().unwrap() < 3000, "{outcome}");
}

#[test]
fn the_host_the_shares_and_the_network_are_out_of_reach() {
    let script = r#"
        for path in /Users /private /image /run-share /guest; do [ -e "$path" ] && echo "sees $path"; done
        wget -q -T 2 -O /dev/null http://1.1.1.1 2>/dev/null && echo "reached the network"
        touch /etc/mine 2>/dev/null && echo "wrote the image"
        echo done
    "#;
    let Some(outcome) = sh(script, json!({})) else {
        return;
    };
    assert_eq!(outcome["stdout"], "done\n");
}

#[test]
fn nothing_a_run_writes_is_left_for_the_next_run() {
    let Some(first) = sh(
        "echo left > /tmp/left; echo left > left; ls /tmp",
        json!({}),
    ) else {
        return;
    };
    assert_eq!(first["stdout"], "left\n");
    let Some(second) = sh("ls /tmp; ls", json!({})) else {
        return;
    };
    assert_eq!(second["stdout"], "main.sh\n");
}

#[test]
fn output_past_the_limit_is_cut_and_marked() {
    let Some(outcome) = sh("yes | head -c 200000", json!({})) else {
        return;
    };
    assert_eq!(outcome["truncated"], true);
    assert_eq!(outcome["stdout"].as_str().unwrap().len(), 64 * 1024);
}

#[test]
fn a_program_missing_from_the_image_says_so() {
    let Some(binary) = sandbox() else { return };
    let store = store();
    let request = json!({ "image": IMAGE, "files": {}, "command": ["python3", "-c", "1"] });
    let outcome = call(binary, &["run", "--store", &store], Some(&request));
    assert_eq!(outcome["exit"], 127);
    assert!(
        outcome["stderr"]
            .as_str()
            .unwrap()
            .contains("not in this image"),
        "{outcome}"
    );
}
