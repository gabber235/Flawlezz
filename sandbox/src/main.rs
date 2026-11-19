//! `flawlezz-sandbox`: the engine's way to run code in a throwaway Linux micro VM.
//!
//! ```text
//! flawlezz-sandbox probe                          can this computer run code? {"available": ...}
//! flawlezz-sandbox pull <image> --store <dir>     fetch an image ahead of its first run
//! flawlezz-sandbox run --store <dir>              a run request on stdin, its outcome on stdout
//! flawlezz-sandbox images --store <dir>           the images kept: [{"image": ..., "bytes": ...}]
//! ```
//!
//! Results go to stdout as one JSON value; failures as `{"error": "..."}` with exit code 1.
//! The guest program is found beside this one, or at `FLAWLEZZ_SANDBOX_GUEST`.

use sandbox::registry::HttpRegistry;
use sandbox::store::Store;
use std::path::PathBuf;
use std::process::ExitCode;

#[cfg(vm_host)]
mod vm;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let result = match args.first().map(String::as_str) {
        Some("probe") => Ok(probe()),
        Some("pull") => pull(&args[1..]),
        Some("run") => run(&args[1..]),
        Some("images") => images(&args[1..]),
        #[cfg(vm_host)]
        Some("vm") => boot(&args[1..]),
        _ => Err("usage: flawlezz-sandbox probe | pull <image> --store <dir> | run --store <dir> | images --store <dir>".to_owned()),
    };
    match result {
        Ok(value) => {
            println!("{value}");
            ExitCode::SUCCESS
        }
        Err(error) => {
            println!("{}", serde_json::json!({ "error": error }));
            ExitCode::FAILURE
        }
    }
}

fn store_dir(args: &[String]) -> Result<PathBuf, String> {
    args.windows(2)
        .find_map(|pair| match pair {
            [flag, dir] if flag == "--store" => Some(PathBuf::from(dir)),
            _ => None,
        })
        .ok_or_else(|| "--store <dir> is required".to_owned())
}

fn pull(args: &[String]) -> Result<serde_json::Value, String> {
    let reference = args
        .first()
        .filter(|a| !a.starts_with("--"))
        .ok_or("pull needs an image")?;
    let store = Store::new(store_dir(args)?);
    let image = store
        .image(reference, &HttpRegistry::default())
        .map_err(|e| e.to_string())?;
    Ok(
        serde_json::json!({ "root": image.root, "env": image.config.env, "workingDir": image.config.working_dir }),
    )
}

fn images(args: &[String]) -> Result<serde_json::Value, String> {
    let images = Store::new(store_dir(args)?)
        .images()
        .map_err(|e| e.to_string())?;
    Ok(serde_json::to_value(images).expect("a list of images always serializes"))
}

/// Whether runs can happen here, and if not, why in words for the settings page.
fn probe() -> serde_json::Value {
    match unavailable() {
        None => serde_json::json!({ "available": true, "backend": "libkrun" }),
        Some(reason) => serde_json::json!({ "available": false, "reason": reason }),
    }
}

fn unavailable() -> Option<String> {
    if guest_path().is_err() {
        return Some("the sandbox's guest program is missing".to_owned());
    }
    platform_unavailable()
}

#[cfg(all(target_os = "macos", target_arch = "aarch64"))]
fn platform_unavailable() -> Option<String> {
    let output = std::process::Command::new("/usr/sbin/sysctl")
        .args(["-n", "kern.hv_support"])
        .output()
        .ok()?;
    (String::from_utf8_lossy(&output.stdout).trim() != "1")
        .then(|| "this Mac does not allow virtual machines".to_owned())
}

#[cfg(target_os = "linux")]
fn platform_unavailable() -> Option<String> {
    let kvm = std::fs::OpenOptions::new()
        .read(true)
        .write(true)
        .open("/dev/kvm");
    kvm.is_err().then(|| {
        "running code needs KVM: /dev/kvm is missing or this user may not use it".to_owned()
    })
}

#[cfg(all(target_os = "macos", not(target_arch = "aarch64")))]
fn platform_unavailable() -> Option<String> {
    Some("running code needs a Mac with Apple silicon".to_owned())
}

#[cfg(target_os = "windows")]
fn platform_unavailable() -> Option<String> {
    Some("running code on Windows comes through WSL 2, which is not built yet".to_owned())
}

fn guest_path() -> Result<PathBuf, String> {
    let path = match std::env::var_os("FLAWLEZZ_SANDBOX_GUEST") {
        Some(path) => PathBuf::from(path),
        None => std::env::current_exe()
            .map_err(|e| e.to_string())?
            .with_file_name("flawlezz-sandbox-guest"),
    };
    if path.is_file() {
        Ok(path)
    } else {
        Err(format!(
            "the guest program is missing at {}",
            path.display()
        ))
    }
}

#[cfg(vm_host)]
fn run(args: &[String]) -> Result<serde_json::Value, String> {
    use sandbox::host::{PLAN_FILE, VmPlan, read_outcome, vm_root, write_job};
    use sandbox::job::Job;
    use sandbox::request::RunRequest;
    use std::time::{Duration, Instant};

    if let Some(reason) = unavailable() {
        return Err(reason);
    }
    let request: RunRequest = serde_json::from_reader(std::io::stdin())
        .map_err(|e| format!("reading the run request: {e}"))?;
    let run = request.check().map_err(|e| e.to_string())?;
    let store = Store::new(store_dir(args)?);
    let image = store
        .image(&run.image, &HttpRegistry::default())
        .map_err(|e| e.to_string())?;
    let guest = std::fs::read(guest_path()?).map_err(|e| e.to_string())?;
    let root = vm_root(store.dir(), &guest).map_err(|e| e.to_string())?;

    let runs = store.dir().join("runs");
    std::fs::create_dir_all(&runs).map_err(|e| e.to_string())?;
    let folder = tempfile::Builder::new()
        .prefix("run-")
        .tempdir_in(&runs)
        .map_err(|e| e.to_string())?;
    let mut job = Job::new(run.files, run.command, &image.config.env, run.limits);
    if run.limits.network {
        job.resolv_conf = std::fs::read_to_string("/etc/resolv.conf").ok();
    }
    write_job(folder.path(), &job).map_err(|e| e.to_string())?;
    let plan = VmPlan {
        root,
        image: image.root,
        run: folder.path().to_path_buf(),
        cpus: run.limits.cpus,
        memory_mb: run.limits.memory_mb,
        network: run.limits.network,
    };
    std::fs::write(
        folder.path().join(PLAN_FILE),
        serde_json::to_vec(&plan).map_err(|e| e.to_string())?,
    )
    .map_err(|e| e.to_string())?;

    let mut child = std::process::Command::new(std::env::current_exe().map_err(|e| e.to_string())?)
        .arg("vm")
        .arg(folder.path())
        .stdin(std::process::Stdio::null())
        .stdout(std::process::Stdio::null())
        .stderr(std::process::Stdio::piped())
        .spawn()
        .map_err(|e| format!("starting the VM: {e}"))?;
    // The guest keeps the run's own clock; this one only stops a VM that hangs while booting.
    let deadline = Instant::now() + Duration::from_secs(u64::from(run.limits.seconds) + 30);
    loop {
        if child.try_wait().map_err(|e| e.to_string())?.is_some() {
            break;
        }
        if Instant::now() > deadline {
            let _ = child.kill();
            let _ = child.wait();
            return Err("the VM did not finish in time".to_owned());
        }
        std::thread::sleep(Duration::from_millis(10));
    }
    let outcome = read_outcome(folder.path()).map_err(|error| {
        let mut stderr = String::new();
        if let Some(mut pipe) = child.stderr.take() {
            let _ = std::io::Read::read_to_string(&mut pipe, &mut stderr);
        }
        if stderr.trim().is_empty() {
            error
        } else {
            format!("{error}: {}", stderr.trim())
        }
    })?;
    Ok(serde_json::to_value(outcome).expect("an outcome always serializes"))
}

#[cfg(not(vm_host))]
fn run(_args: &[String]) -> Result<serde_json::Value, String> {
    Err(unavailable().unwrap_or_else(|| "this build cannot start VMs".to_owned()))
}

/// The internal `vm` command: boots one VM for a prepared run folder and becomes it.
#[cfg(vm_host)]
fn boot(args: &[String]) -> Result<serde_json::Value, String> {
    use sandbox::host::{CONSOLE_FILE, PLAN_FILE, VmPlan};
    use sandbox::job::{GUEST_PATH, IMAGE_TAG, RUN_TAG};

    let folder = PathBuf::from(args.first().ok_or("vm needs a run folder")?);
    let plan: VmPlan =
        serde_json::from_slice(&std::fs::read(folder.join(PLAN_FILE)).map_err(|e| e.to_string())?)
            .map_err(|e| e.to_string())?;
    let console = folder.join(CONSOLE_FILE);
    let config = vm::VmConfig {
        root: &plan.root,
        shares: vec![(IMAGE_TAG, &plan.image, true), (RUN_TAG, &plan.run, false)],
        cpus: plan.cpus,
        memory_mb: plan.memory_mb,
        network: plan.network,
        console: &console,
        exec: GUEST_PATH,
    };
    Err(vm::enter(&config))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn args(list: &[&str]) -> Vec<String> {
        list.iter().map(|&a| a.to_owned()).collect()
    }

    #[test]
    fn the_store_is_found_anywhere_after_the_command() {
        assert_eq!(
            store_dir(&args(&["python:3", "--store", "/s"])),
            Ok(PathBuf::from("/s"))
        );
        assert_eq!(
            store_dir(&args(&["--store", "/s"])),
            Ok(PathBuf::from("/s"))
        );
        assert_eq!(
            store_dir(&args(&["--store", "/first", "--store", "/second"])),
            Ok(PathBuf::from("/first"))
        );
    }

    #[test]
    fn a_missing_store_is_an_error() {
        for list in [&[][..], &["--store"], &["python:3"], &["/s", "--store"]] {
            assert_eq!(
                store_dir(&args(list)),
                Err("--store <dir> is required".to_owned()),
                "{list:?}"
            );
        }
    }

    #[test]
    fn pull_needs_an_image_before_its_flags() {
        assert_eq!(
            pull(&args(&["--store", "/s"])),
            Err("pull needs an image".to_owned())
        );
        assert_eq!(pull(&args(&[])), Err("pull needs an image".to_owned()));
    }

    #[test]
    fn pull_refuses_a_bad_reference_before_reaching_any_registry() {
        let store = tempfile::tempdir().unwrap();
        let dir = store.path().to_string_lossy().into_owned();
        assert_eq!(
            pull(&args(&["Not A Ref", "--store", &dir])),
            Err(r#""Not A Ref" is not an image reference"#.to_owned())
        );
    }

    #[test]
    fn an_empty_store_lists_no_images() {
        let store = tempfile::tempdir().unwrap();
        let dir = store.path().to_string_lossy().into_owned();
        assert_eq!(images(&args(&["--store", &dir])), Ok(serde_json::json!([])));
    }
}
