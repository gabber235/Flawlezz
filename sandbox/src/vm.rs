//! Booting one VM with libkrun. `krun_start_enter` takes over the calling process and exits
//! it with the guest's exit code, so each VM gets a process of its own: the sandbox runs itself
//! with the internal `vm` command, and the parent keeps the clock.
#![expect(
    unsafe_code,
    reason = "libkrun is a C library; this module is the one place that calls it"
)]

use std::ffi::{CString, c_char};
use std::path::Path;
use std::ptr;

unsafe extern "C" {
    fn krun_set_log_level(level: u32) -> i32;
    fn krun_create_ctx() -> i32;
    fn krun_set_vm_config(ctx: u32, vcpus: u8, ram_mib: u32) -> i32;
    fn krun_add_virtiofs3(
        ctx: u32,
        tag: *const c_char,
        path: *const c_char,
        shm_size: u64,
        read_only: bool,
    ) -> i32;
    fn krun_set_workdir(ctx: u32, path: *const c_char) -> i32;
    fn krun_set_exec(
        ctx: u32,
        path: *const c_char,
        argv: *const *const c_char,
        envp: *const *const c_char,
    ) -> i32;
    fn krun_disable_implicit_vsock(ctx: u32) -> i32;
    fn krun_set_console_output(ctx: u32, path: *const c_char) -> i32;
    fn krun_start_enter(ctx: u32) -> i32;
}

/// libkrun's tag for the root filesystem.
const ROOT_TAG: &str = "/dev/root";

/// One VM: its own tiny root, the shares it gets, and its size.
pub struct VmConfig<'a> {
    pub root: &'a Path,
    /// `(tag, host folder, read only)`.
    pub shares: Vec<(&'a str, &'a Path, bool)>,
    pub cpus: u8,
    pub memory_mb: u32,
    pub network: bool,
    /// The kernel's and init's console, kept out of the run's own output.
    pub console: &'a Path,
    pub exec: &'a str,
}

/// Boots the VM and never returns on success; the process exits with the guest's exit code.
pub fn enter(config: &VmConfig) -> String {
    let c = |text: &str| CString::new(text).expect("paths and tags hold no NUL");
    let path = |p: &Path| c(&p.to_string_lossy());
    let check = |step: &str, result: i32| {
        if result < 0 {
            Err(format!("{step} failed ({result})"))
        } else {
            Ok(())
        }
    };
    let started: Result<(), String> = (|| unsafe {
        krun_set_log_level(0);
        let ctx = krun_create_ctx();
        check("creating the VM", ctx)?;
        let ctx = ctx as u32;
        check(
            "sizing the VM",
            krun_set_vm_config(ctx, config.cpus, config.memory_mb),
        )?;
        check(
            "sharing the root",
            krun_add_virtiofs3(
                ctx,
                c(ROOT_TAG).as_ptr(),
                path(config.root).as_ptr(),
                0,
                true,
            ),
        )?;
        for (tag, folder, read_only) in &config.shares {
            check(
                "sharing a folder",
                krun_add_virtiofs3(ctx, c(tag).as_ptr(), path(folder).as_ptr(), 0, *read_only),
            )?;
        }
        if !config.network {
            check("turning the network off", krun_disable_implicit_vsock(ctx))?;
        }
        check(
            "setting the console",
            krun_set_console_output(ctx, path(config.console).as_ptr()),
        )?;
        check(
            "setting the working directory",
            krun_set_workdir(ctx, c("/").as_ptr()),
        )?;
        let exec = c(config.exec);
        let argv: [*const c_char; 1] = [ptr::null()];
        let envp: [*const c_char; 1] = [ptr::null()];
        check(
            "setting the program",
            krun_set_exec(ctx, exec.as_ptr(), argv.as_ptr(), envp.as_ptr()),
        )?;
        check("starting the VM", krun_start_enter(ctx))
    })();
    started
        .err()
        .unwrap_or_else(|| "the VM returned without running".to_owned())
}
