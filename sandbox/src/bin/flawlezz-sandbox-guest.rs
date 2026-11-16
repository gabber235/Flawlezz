//! The guest: the one program in the VM's own root. It runs as root inside the VM, builds a
//! throwaway layer over the read only image, puts the learner's files in `/work`, runs the
//! command as an unprivileged user under its time limit, and writes what came out.
//!
//! It is built for Linux only, statically, and shipped beside the sandbox.

#[cfg(target_os = "linux")]
fn main() {
    linux::main()
}

#[cfg(not(target_os = "linux"))]
fn main() {
    eprintln!("flawlezz-sandbox-guest runs inside the sandbox's Linux VM only");
    std::process::exit(2);
}

#[cfg(target_os = "linux")]
mod linux {
    use sandbox::job::{
        IMAGE_MOUNT, IMAGE_TAG, JOB_FILE, Job, OUTCOME_FILE, RUN_MOUNT, RUN_TAG, RUN_UID, WORK_DIR,
    };
    use sandbox::request::{OUTPUT_LIMIT, Outcome};
    use std::ffi::{CString, c_int};
    use std::fs;
    use std::io::{self, Read};
    use std::os::fd::{AsRawFd, FromRawFd, OwnedFd};
    use std::os::unix::fs::{PermissionsExt, chown};
    use std::path::Path;
    use std::ptr;
    use std::time::{Duration, Instant};

    /// Sets a hard limit; the resource's type differs between C libraries, so this is a macro.
    macro_rules! limit {
        ($resource:expr, $value:expr) => {
            libc::setrlimit(
                $resource,
                &libc::rlimit {
                    rlim_cur: $value,
                    rlim_max: $value,
                },
            )
        };
    }

    const LAYER: &str = "/layer";
    const MERGED: &str = "/layer/merged";

    pub fn main() {
        let outcome = mount_share(RUN_TAG, RUN_MOUNT, 0).and_then(|()| run());
        let written = match outcome {
            Ok(outcome) => serde_json::to_vec(&outcome).expect("an outcome always serializes"),
            Err(error) => serde_json::to_vec(&serde_json::json!({ "error": error }))
                .expect("an error always serializes"),
        };
        let _ = fs::write(Path::new(RUN_MOUNT).join(OUTCOME_FILE), written);
        unsafe { libc::sync() };
    }

    fn run() -> Result<Outcome, String> {
        let job: Job = serde_json::from_slice(
            &fs::read(Path::new(RUN_MOUNT).join(JOB_FILE))
                .map_err(|e| format!("reading the job: {e}"))?,
        )
        .map_err(|e| format!("reading the job: {e}"))?;
        mount_share(IMAGE_TAG, IMAGE_MOUNT, libc::MS_RDONLY)?;
        build_layer()?;
        if let Some(resolv) = &job.resolv_conf {
            let etc = Path::new(MERGED).join("etc");
            fs::create_dir_all(&etc).map_err(|e| e.to_string())?;
            fs::write(etc.join("resolv.conf"), resolv)
                .map_err(|e| format!("writing /etc/resolv.conf: {e}"))?;
        }
        write_files(&job)?;
        execute(&job)
    }

    fn mount_share(tag: &str, at: &str, flags: libc::c_ulong) -> Result<(), String> {
        fs::create_dir_all(at).map_err(|e| format!("making {at}: {e}"))?;
        mount(tag, at, "virtiofs", flags, None)
    }

    /// A tmpfs upper layer over the image: everything the run writes vanishes with the VM.
    fn build_layer() -> Result<(), String> {
        fs::create_dir_all(LAYER).map_err(|e| e.to_string())?;
        mount("tmpfs", LAYER, "tmpfs", 0, Some("mode=0755"))?;
        for dir in ["upper", "work", "merged"] {
            fs::create_dir(Path::new(LAYER).join(dir)).map_err(|e| e.to_string())?;
        }
        mount(
            "overlay",
            MERGED,
            "overlay",
            0,
            Some(&format!(
                "lowerdir={IMAGE_MOUNT},upperdir={LAYER}/upper,workdir={LAYER}/work"
            )),
        )?;
        for (dir, mode) in [("proc", 0o555), ("dev", 0o755), ("tmp", 0o1777)] {
            let path = Path::new(MERGED).join(dir);
            fs::create_dir_all(&path).map_err(|e| e.to_string())?;
            fs::set_permissions(&path, fs::Permissions::from_mode(mode))
                .map_err(|e| e.to_string())?;
        }
        mount(
            "proc",
            &format!("{MERGED}/proc"),
            "proc",
            libc::MS_NOSUID | libc::MS_NODEV | libc::MS_NOEXEC,
            None,
        )?;
        mount(
            "/dev",
            &format!("{MERGED}/dev"),
            "",
            libc::MS_BIND | libc::MS_REC,
            None,
        )
    }

    fn write_files(job: &Job) -> Result<(), String> {
        let work = Path::new(MERGED).join(WORK_DIR.trim_start_matches('/'));
        let owned = |path: &Path| {
            chown(path, Some(RUN_UID), Some(RUN_UID))
                .map_err(|e| format!("{}: {e}", path.display()))
        };
        fs::create_dir_all(&work).map_err(|e| e.to_string())?;
        owned(&work)?;
        for file in &job.files {
            let target = work.join(&file.path);
            // Every parent the file needs, owned by the learner too.
            let mut dir = work.clone();
            for part in Path::new(&file.path)
                .parent()
                .into_iter()
                .flat_map(Path::components)
            {
                dir.push(part);
                if !dir.exists() {
                    fs::create_dir(&dir).map_err(|e| e.to_string())?;
                    owned(&dir)?;
                }
            }
            fs::write(&target, &file.contents).map_err(|e| format!("{}: {e}", file.path))?;
            owned(&target)?;
        }
        Ok(())
    }

    fn execute(job: &Job) -> Result<Outcome, String> {
        let (out_read, out_write) = pipe()?;
        let (err_read, err_write) = pipe()?;
        let argv: Vec<CString> = job
            .command
            .iter()
            .map(|a| CString::new(a.as_str()))
            .collect::<Result<_, _>>()
            .map_err(|_| "the command holds a NUL byte")?;
        let env: Vec<(CString, CString)> = job
            .env
            .iter()
            .filter_map(|entry| {
                entry
                    .split_once('=')
                    .and_then(|(k, v)| Some((CString::new(k).ok()?, CString::new(v).ok()?)))
            })
            .collect();
        let root = CString::new(MERGED).expect("a constant path");
        let work = CString::new(WORK_DIR).expect("a constant path");

        let started = Instant::now();
        let pid = unsafe { libc::fork() };
        if pid < 0 {
            return Err(format!("fork: {}", io::Error::last_os_error()));
        }
        if pid == 0 {
            // The child: only async signal safe calls until exec, then report a failed exec on stderr.
            unsafe {
                libc::dup2(out_write.as_raw_fd(), 1);
                libc::dup2(err_write.as_raw_fd(), 2);
                let devnull = libc::open(c"/dev/null".as_ptr(), libc::O_RDONLY);
                libc::dup2(devnull, 0);
                libc::setsid();
                if libc::chroot(root.as_ptr()) != 0 || libc::chdir(work.as_ptr()) != 0 {
                    libc::_exit(126);
                }
                let groups: [libc::gid_t; 0] = [];
                if libc::setgroups(0, groups.as_ptr()) != 0
                    || libc::setgid(RUN_UID) != 0
                    || libc::setuid(RUN_UID) != 0
                {
                    libc::_exit(126);
                }
                limit!(libc::RLIMIT_NPROC, 256);
                limit!(libc::RLIMIT_FSIZE, 256 * 1024 * 1024);
                limit!(libc::RLIMIT_CORE, 0);
                libc::clearenv();
                for (key, value) in &env {
                    libc::setenv(key.as_ptr(), value.as_ptr(), 1);
                }
                let mut pointers: Vec<*const libc::c_char> =
                    argv.iter().map(|a| a.as_ptr()).collect();
                pointers.push(ptr::null());
                libc::execvp(pointers[0], pointers.as_ptr());
                let message = b"the program could not be started: it is not in this image\n";
                libc::write(2, message.as_ptr().cast(), message.len());
                libc::_exit(127);
            }
        }
        drop(out_write);
        drop(err_write);

        let deadline = started + Duration::from_secs(job.seconds.into());
        let (stdout, stderr, truncated, timed_out) = collect(out_read, err_read, pid, deadline);
        let mut status: c_int = 0;
        unsafe { libc::waitpid(pid, &mut status, 0) };
        let millis = started.elapsed().as_millis() as u64;
        let exit = libc::WIFEXITED(status).then(|| libc::WEXITSTATUS(status));
        Ok(Outcome {
            exit: if timed_out { None } else { exit },
            stdout,
            stderr,
            truncated,
            timed_out,
            millis,
        })
    }

    /// Reads both streams until they close or the deadline passes; at the deadline the whole
    /// process group is killed.
    fn collect(
        out: OwnedFd,
        err: OwnedFd,
        pid: libc::pid_t,
        deadline: Instant,
    ) -> (String, String, bool, bool) {
        let mut buffers = [Vec::new(), Vec::new()];
        let mut open = [Some(fs::File::from(out)), Some(fs::File::from(err))];
        let mut truncated = false;
        let mut timed_out = false;
        while open.iter().any(Option::is_some) {
            let remaining = deadline.saturating_duration_since(Instant::now());
            if remaining.is_zero() {
                unsafe { libc::kill(-pid, libc::SIGKILL) };
                timed_out = true;
                break;
            }
            let mut fds: Vec<libc::pollfd> = open
                .iter()
                .flatten()
                .map(|f| libc::pollfd {
                    fd: f.as_raw_fd(),
                    events: libc::POLLIN,
                    revents: 0,
                })
                .collect();
            let ready = unsafe {
                libc::poll(
                    fds.as_mut_ptr(),
                    fds.len() as libc::nfds_t,
                    remaining.as_millis().min(i32::MAX as u128) as c_int,
                )
            };
            if ready <= 0 {
                continue;
            }
            for (index, slot) in open.iter_mut().enumerate() {
                let Some(file) = slot else { continue };
                let polled = fds
                    .iter()
                    .find(|p| p.fd == file.as_raw_fd())
                    .map_or(0, |p| p.revents);
                if polled == 0 {
                    continue;
                }
                let mut chunk = [0u8; 8192];
                match file.read(&mut chunk) {
                    Ok(0) | Err(_) => *slot = None,
                    Ok(read) => {
                        let room = OUTPUT_LIMIT.saturating_sub(buffers[index].len());
                        truncated |= read > room;
                        buffers[index].extend_from_slice(&chunk[..read.min(room)]);
                    }
                }
            }
        }
        let [out, err] = buffers.map(|bytes| String::from_utf8_lossy(&bytes).into_owned());
        (out, err, truncated, timed_out)
    }

    fn mount(
        source: &str,
        target: &str,
        kind: &str,
        flags: libc::c_ulong,
        data: Option<&str>,
    ) -> Result<(), String> {
        let c = |s: &str| CString::new(s).expect("mount arguments hold no NUL");
        let (source_c, target_c, kind_c) = (c(source), c(target), c(kind));
        let data_c = data.map(c);
        let result = unsafe {
            libc::mount(
                source_c.as_ptr(),
                target_c.as_ptr(),
                if kind.is_empty() {
                    ptr::null()
                } else {
                    kind_c.as_ptr()
                },
                flags,
                data_c.as_ref().map_or(ptr::null(), |d| d.as_ptr().cast()),
            )
        };
        if result == 0 {
            Ok(())
        } else {
            Err(format!("mounting {target}: {}", io::Error::last_os_error()))
        }
    }

    fn pipe() -> Result<(OwnedFd, OwnedFd), String> {
        let mut fds = [0 as c_int; 2];
        if unsafe { libc::pipe2(fds.as_mut_ptr(), libc::O_CLOEXEC) } != 0 {
            return Err(format!("pipe: {}", io::Error::last_os_error()));
        }
        Ok(unsafe { (OwnedFd::from_raw_fd(fds[0]), OwnedFd::from_raw_fd(fds[1])) })
    }
}
