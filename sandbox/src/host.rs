//! The host side of a run: the VM's own root, the run folder, and reading back what the guest
//! wrote. Booting the VM itself is the sandbox program's `vm` command (see `vm.rs`).

use crate::job::{GUEST_PATH, IMAGE_MOUNT, Job, OUTCOME_FILE, RUN_MOUNT};
use crate::request::Outcome;
use serde::{Deserialize, Serialize};
use std::fs;
use std::io;
use std::path::{Path, PathBuf};

/// Folders the VM's root must already have: libkrun's init mounts the kernel's file systems
/// there, and the guest mounts its shares and layer. The root is shared read only.
const ROOT_DIRS: [&str; 8] = [
    "dev",
    "proc",
    "sys",
    "tmp",
    "run",
    "layer",
    IMAGE_MOUNT,
    RUN_MOUNT,
];

/// Makes (or refreshes) the VM's root in the store: the folders above and the guest program.
pub fn vm_root(store: &Path, guest: &[u8]) -> io::Result<PathBuf> {
    let root = store.join("vm-root");
    for dir in ROOT_DIRS {
        fs::create_dir_all(root.join(dir.trim_start_matches('/')))?;
    }
    let target = root.join(GUEST_PATH.trim_start_matches('/'));
    if fs::read(&target).ok().as_deref() != Some(guest) {
        // A name of its own, so runs starting at once never write into each other's copy.
        let mut fresh = tempfile::NamedTempFile::new_in(&root)?;
        io::Write::write_all(&mut fresh, guest)?;
        set_executable(fresh.path())?;
        fresh.persist(&target).map_err(|e| e.error)?;
    }
    Ok(root)
}

/// What the parent hands its `vm` child: everything needed to boot one VM.
#[derive(Debug, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct VmPlan {
    pub root: PathBuf,
    pub image: PathBuf,
    pub run: PathBuf,
    pub cpus: u8,
    pub memory_mb: u32,
    pub network: bool,
}

pub const PLAN_FILE: &str = "vm.json";
pub const CONSOLE_FILE: &str = "console.log";

/// Writes the job into a fresh run folder.
pub fn write_job(run: &Path, job: &Job) -> io::Result<()> {
    fs::write(run.join(crate::job::JOB_FILE), serde_json::to_vec(job)?)
}

/// What the guest wrote: the outcome, or why it could not run the command.
pub fn read_outcome(run: &Path) -> Result<Outcome, String> {
    let Ok(bytes) = fs::read(run.join(OUTCOME_FILE)) else {
        return Err("the VM stopped before the run finished".to_owned());
    };
    if let Ok(outcome) = serde_json::from_slice::<Outcome>(&bytes) {
        return Ok(outcome);
    }
    let error = serde_json::from_slice::<serde_json::Value>(&bytes)
        .ok()
        .and_then(|v| v.get("error")?.as_str().map(str::to_owned));
    Err(error.unwrap_or_else(|| "the VM wrote an unreadable result".to_owned()))
}

#[cfg(unix)]
fn set_executable(path: &Path) -> io::Result<()> {
    use std::os::unix::fs::PermissionsExt;
    fs::set_permissions(path, fs::Permissions::from_mode(0o755))
}

#[cfg(not(unix))]
fn set_executable(_path: &Path) -> io::Result<()> {
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_vm_root_holds_the_guest_and_the_mount_points_and_follows_a_new_guest() {
        let store = tempfile::tempdir().unwrap();
        let root = vm_root(store.path(), b"guest one").unwrap();
        assert_eq!(fs::read(root.join("guest")).unwrap(), b"guest one");
        for dir in ["dev", "proc", "image", "run-share", "layer"] {
            assert!(root.join(dir).is_dir(), "{dir}");
        }
        vm_root(store.path(), b"guest two").unwrap();
        assert_eq!(fs::read(root.join("guest")).unwrap(), b"guest two");
    }

    #[test]
    fn a_guest_failure_comes_back_as_its_reason() {
        let run = tempfile::tempdir().unwrap();
        assert_eq!(
            read_outcome(run.path()),
            Err("the VM stopped before the run finished".to_owned())
        );
        fs::write(
            run.path().join(OUTCOME_FILE),
            r#"{"error":"mounting /image: No such device"}"#,
        )
        .unwrap();
        assert_eq!(
            read_outcome(run.path()),
            Err("mounting /image: No such device".to_owned())
        );
        let outcome = Outcome {
            exit: Some(0),
            stdout: "ok\n".into(),
            stderr: String::new(),
            truncated: false,
            timed_out: false,
            millis: 12,
        };
        fs::write(
            run.path().join(OUTCOME_FILE),
            serde_json::to_vec(&outcome).unwrap(),
        )
        .unwrap();
        assert_eq!(read_outcome(run.path()), Ok(outcome));
    }

    #[test]
    fn an_outcome_that_is_neither_a_result_nor_an_error_is_unreadable() {
        let run = tempfile::tempdir().unwrap();
        for written in [
            "",
            "not json",
            "{}",
            r#"{"error":5}"#,
            r#"{"exit":0}"#,
            "null",
        ] {
            fs::write(run.path().join(OUTCOME_FILE), written).unwrap();
            assert_eq!(
                read_outcome(run.path()),
                Err("the VM wrote an unreadable result".to_owned()),
                "{written:?}"
            );
        }
    }

    #[cfg(unix)]
    #[test]
    fn the_guest_is_executable_and_refreshing_leaves_no_copies_behind() {
        use std::os::unix::fs::PermissionsExt as _;
        let store = tempfile::tempdir().unwrap();
        let root = vm_root(store.path(), b"guest").unwrap();
        vm_root(store.path(), b"guest").unwrap();
        vm_root(store.path(), b"newer guest").unwrap();
        let mode = fs::metadata(root.join("guest"))
            .unwrap()
            .permissions()
            .mode();
        assert_eq!(mode & 0o777, 0o755);
        let mut names: Vec<String> = fs::read_dir(&root)
            .unwrap()
            .map(|entry| entry.unwrap().file_name().to_string_lossy().into_owned())
            .collect();
        names.sort();
        assert_eq!(
            names,
            [
                "dev",
                "guest",
                "image",
                "layer",
                "proc",
                "run",
                "run-share",
                "sys",
                "tmp"
            ]
        );
    }

    #[test]
    fn the_job_and_the_plan_round_trip_through_their_files() {
        let run = tempfile::tempdir().unwrap();
        let job = Job::new(
            vec![],
            vec!["true".into()],
            &[],
            crate::request::Limits::DEFAULT,
        );
        write_job(run.path(), &job).unwrap();
        let read: Job =
            serde_json::from_slice(&fs::read(run.path().join(crate::job::JOB_FILE)).unwrap())
                .unwrap();
        assert_eq!(read, job);

        let plan = VmPlan {
            root: "/r".into(),
            image: "/i".into(),
            run: run.path().to_path_buf(),
            cpus: 2,
            memory_mb: 1024,
            network: true,
        };
        let json = serde_json::to_value(&plan).unwrap();
        assert_eq!(json["memoryMb"], 1024);
        let back: VmPlan = serde_json::from_value(json).unwrap();
        assert_eq!((back.root, back.cpus, back.network), (plan.root, 2, true));
    }
}
