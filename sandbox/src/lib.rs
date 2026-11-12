//! The sandbox: runs a learner's code in nearly any language inside a throwaway Linux micro
//! VM. A language is a container image; a run is files, a command and limits, and it leaves
//! nothing behind.

pub mod host;
pub mod image;
pub mod job;
pub mod layers;
pub mod registry;
pub mod request;
pub mod store;
