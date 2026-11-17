//! The sandbox: runs a learner's code in nearly any language inside a throwaway Linux micro
//! VM. A language is a container image; a run is files, a command and limits, and it leaves
//! nothing behind.

#![cfg_attr(
    test,
    expect(
        dead_code_pub_in_binary,
        reason = "the unit test harness is a binary, so this library's public items look unused there; the sandbox program uses them"
    )
)]

pub mod host;
pub mod image;
pub mod job;
pub mod layers;
pub mod registry;
pub mod request;
pub mod store;
