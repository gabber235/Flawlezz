//! Builds the Swift speech libraries on macOS and links them, then runs Tauri's build step.
//! A failure stops the build with a message naming the step that failed.

use std::{env, error::Error, path::Path, process::Command};

/// What every build step returns: an error stops the build with its message.
type Built = Result<(), Box<dyn Error>>;

fn main() -> Built {
    if env::var("CARGO_CFG_TARGET_OS").as_deref() == Ok("macos") {
        build_apple_speech()?;
        build_fluid_speech()?;
    }
    tauri_build::build();
    Ok(())
}

/// Builds the swift/FluidSpeech package (Fluid Speech Pro through FluidAudio) into a static
/// library and links it.
///
/// SwiftPM puts the package's own code and every dependency into one archive, and the Swift
/// objects name their runtime libraries and frameworks themselves (autolinking), so the search
/// paths build_apple_speech adds are enough for them. The build directory lives in OUT_DIR, so
/// SwiftPM's own incremental build applies and the source tree stays clean. The package's
/// minimum macOS is the app's (MACOSX_DEPLOYMENT_TARGET, 14.0), so the linker sees no newer objects.
fn build_fluid_speech() -> Built {
    let package = "swift/FluidSpeech";
    for path in ["Package.swift", "Package.resolved", "Sources"] {
        println!("cargo:rerun-if-changed={package}/{path}");
    }

    let out_dir = env::var("OUT_DIR").map_err(|error| format!("cargo sets OUT_DIR: {error}"))?;
    let scratch = Path::new(&out_dir).join("fluid-speech");
    let swift = xcrun(&["--sdk", "macosx", "--find", "swift"])?;
    // SwiftPM inherits CC from the Nix shell. Its wrapper injects Nix libc++
    // headers into FluidAudio's FastClusterWrapper even after SDKROOT is cleared.
    // Keep the native dependencies on the same Xcode toolchain as Swift.
    let clang = xcrun(&["--sdk", "macosx", "--find", "clang"])?;
    let clangxx = xcrun(&["--sdk", "macosx", "--find", "clang++"])?;
    let status = Command::new(&swift)
        .env_remove("DEVELOPER_DIR")
        .env_remove("SDKROOT")
        .env("CC", clang)
        .env("CXX", clangxx)
        .args([
            "build",
            "-c",
            "release",
            "--package-path",
            package,
            "--scratch-path",
        ])
        .arg(&scratch)
        .status()
        .map_err(|error| format!("swift build could not run: {error}"))?;
    if !status.success() {
        return Err(format!("swift build failed on {package}").into());
    }

    let release = scratch.join("release");
    println!("cargo:rustc-link-search=native={}", release.display());
    println!("cargo:rustc-link-lib=static=FluidSpeech");
    // FluidAudio's clustering helper is C++; autolinking does not name the C++ library.
    println!("cargo:rustc-link-lib=c++");
    for framework in ["CoreML", "Accelerate"] {
        println!("cargo:rustc-link-lib=framework={framework}");
    }
    Ok(())
}

/// Compiles swift/AppleSpeech.swift into a static library and links it with the Swift runtime.
///
/// The Swift code needs the system SDK (SpeechAnalyzer is in macOS 26), which can be newer than
/// the SDK a Nix shell puts in DEVELOPER_DIR and SDKROOT, so both are cleared for xcrun and the
/// system SDK's frameworks are searched before the default ones at link time. Newer APIs sit
/// behind `#available`, so the library still loads on older macOS.
fn build_apple_speech() -> Built {
    let source = "swift/AppleSpeech.swift";
    println!("cargo:rerun-if-changed={source}");
    println!("cargo:rerun-if-env-changed=MACOSX_DEPLOYMENT_TARGET");

    let out_dir = env::var("OUT_DIR").map_err(|error| format!("cargo sets OUT_DIR: {error}"))?;
    let arch = match env::var("CARGO_CFG_TARGET_ARCH").as_deref() {
        Ok("aarch64") => "arm64",
        Ok("x86_64") => "x86_64",
        other => return Err(format!("Apple speech has no build for {other:?}").into()),
    };
    let minimum = env::var("MACOSX_DEPLOYMENT_TARGET").unwrap_or_else(|_| "11.0".into());
    let sdk = xcrun(&["--sdk", "macosx", "--show-sdk-path"])?;
    let swiftc = xcrun(&["--sdk", "macosx", "--find", "swiftc"])?;
    let library = Path::new(&out_dir).join("libflawlezz_speech.a");

    let status = Command::new(&swiftc)
        .env_remove("DEVELOPER_DIR")
        .env_remove("SDKROOT")
        .args([
            "-parse-as-library",
            "-swift-version",
            "5",
            "-O",
            "-static",
            "-emit-library",
        ])
        .args(["-module-name", "FlawlezzSpeech", "-sdk", &sdk])
        .arg("-target")
        .arg(format!("{arch}-apple-macosx{minimum}"))
        .arg(source)
        .arg("-o")
        .arg(&library)
        .status()
        .map_err(|error| format!("swiftc could not run: {error}"))?;
    if !status.success() {
        return Err(format!("swiftc failed on {source}").into());
    }

    // The Swift objects name their runtime libraries and frameworks themselves (autolinking);
    // the linker only needs to know where to find them.
    let toolchain_swift = Path::new(&swiftc)
        .parent()
        .and_then(Path::parent)
        .ok_or_else(|| format!("swiftc at {swiftc} sits outside a toolchain"))?
        .join("lib/swift/macosx");
    println!("cargo:rustc-link-search=native={out_dir}");
    println!("cargo:rustc-link-lib=static=flawlezz_speech");
    println!("cargo:rustc-link-search=framework={sdk}/System/Library/Frameworks");
    println!("cargo:rustc-link-search=native={sdk}/usr/lib/swift");
    println!(
        "cargo:rustc-link-search=native={}",
        toolchain_swift.display()
    );
    for framework in [
        "Speech",
        "AVFoundation",
        "AVFAudio",
        "CoreMedia",
        "Foundation",
    ] {
        println!("cargo:rustc-link-lib=framework={framework}");
    }
    println!("cargo:rustc-link-arg=-Wl,-rpath,/usr/lib/swift");
    Ok(())
}

/// Runs the system xcrun, ignoring any SDK a Nix shell selected.
fn xcrun(args: &[&str]) -> Result<String, Box<dyn Error>> {
    let output = Command::new("/usr/bin/xcrun")
        .env_remove("DEVELOPER_DIR")
        .env_remove("SDKROOT")
        .args(args)
        .output()
        .map_err(|error| format!("xcrun could not run: {error}"))?;
    if !output.status.success() {
        return Err(format!(
            "xcrun {args:?} failed: {}",
            String::from_utf8_lossy(&output.stderr)
        )
        .into());
    }
    let printed = String::from_utf8(output.stdout)
        .map_err(|error| format!("xcrun {args:?} printed no UTF-8: {error}"))?;
    Ok(printed.trim().to_string())
}
