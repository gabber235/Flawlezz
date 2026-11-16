//! Links the sandbox program against libkrun on the systems that run VMs with it, found
//! through pkg-config (the devenv provides it). Only the host program links it: the guest is
//! built for Linux inside the VM and must stay a plain static binary.

fn main() {
    println!("cargo:rerun-if-env-changed=PKG_CONFIG_PATH");
    // `vm_host`: this build links libkrun and can boot VMs.
    println!("cargo:rustc-check-cfg=cfg(vm_host)");
    let target = std::env::var("TARGET").unwrap_or_default();
    let hosts_vms =
        target == "aarch64-apple-darwin" || (target.contains("linux") && !target.contains("musl"));
    if !hosts_vms {
        return;
    }
    let libdir = std::process::Command::new("pkg-config")
        .args(["--variable=libdir", "libkrun"])
        .output()
        .ok()
        .filter(|o| o.status.success())
        .map(|o| String::from_utf8_lossy(&o.stdout).trim().to_owned());
    let Some(libdir) = libdir else {
        println!(
            "cargo:warning=libkrun was not found through pkg-config; the sandbox cannot start VMs"
        );
        return;
    };
    println!("cargo:rustc-cfg=vm_host");
    println!("cargo:rustc-link-arg-bin=flawlezz-sandbox=-L{libdir}");
    println!("cargo:rustc-link-arg-bin=flawlezz-sandbox=-lkrun");
    // libkrun opens libkrunfw by file name; the rpaths let the loader find both. The installed
    // runner keeps them beside the program; a dev build finds them in the nix store.
    let beside = if target.contains("apple") {
        "@executable_path"
    } else {
        "$ORIGIN"
    };
    println!("cargo:rustc-link-arg-bin=flawlezz-sandbox=-Wl,-rpath,{beside}");
    println!("cargo:rustc-link-arg-bin=flawlezz-sandbox=-Wl,-rpath,{libdir}");
}
