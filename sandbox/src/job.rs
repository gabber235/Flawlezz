//! What the host hands the guest inside the VM, and where each part lives there.
//!
//! The VM boots from a tiny root that holds only the guest program. Three folders are shared
//! in: the image (read only, so nothing in the VM can change the store), and the run folder
//! with `job.json` in and `outcome.json` out.

use crate::request::{Limits, RunFile};
use serde::{Deserialize, Serialize};

/// Tags and mount points of the folders shared into the VM.
pub const IMAGE_TAG: &str = "image";
pub const RUN_TAG: &str = "run";
pub const IMAGE_MOUNT: &str = "/image";
pub const RUN_MOUNT: &str = "/run-share";
pub const JOB_FILE: &str = "job.json";
pub const OUTCOME_FILE: &str = "outcome.json";
/// Where the guest program sits in the VM's own root.
pub const GUEST_PATH: &str = "/guest";
/// The learner's files and the command's working directory, inside the throwaway layer.
pub const WORK_DIR: &str = "/work";
/// The unprivileged user the command runs as (`nobody` on most images).
pub const RUN_UID: u32 = 65534;

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct Job {
    pub files: Vec<RunFile>,
    pub command: Vec<String>,
    pub env: Vec<String>,
    pub seconds: u32,
    /// The host's resolver settings for `/etc/resolv.conf`, given only when the run may use
    /// the network: images rarely carry their own, and without one no name resolves.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub resolv_conf: Option<String>,
}

impl Job {
    /// The command's environment: the image's own (its `PATH` finds the compilers), with a home
    /// and user that make sense for a throwaway run.
    pub fn new(
        files: Vec<RunFile>,
        command: Vec<String>,
        image_env: &[String],
        limits: Limits,
    ) -> Job {
        let ours = [
            format!("HOME={WORK_DIR}"),
            "USER=learner".to_owned(),
            "LANG=C.UTF-8".to_owned(),
        ];
        let overridden = |entry: &String| ours.iter().any(|own| key(own) == key(entry));
        let mut env: Vec<String> = image_env
            .iter()
            .filter(|entry| entry.contains('=') && !overridden(entry))
            .cloned()
            .collect();
        if !env.iter().any(|entry| key(entry) == "PATH") {
            env.push(
                "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin".to_owned(),
            );
        }
        env.extend(ours);
        Job {
            files,
            command,
            env,
            seconds: limits.seconds,
            resolv_conf: None,
        }
    }
}

fn key(entry: &str) -> &str {
    entry.split_once('=').map_or(entry, |(key, _)| key)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_image_environment_is_kept_with_a_home_for_the_run() {
        let image = [
            "PATH=/usr/local/cargo/bin:/usr/bin".to_owned(),
            "RUSTUP_HOME=/usr/local/rustup".to_owned(),
            "HOME=/root".to_owned(),
            "broken".to_owned(),
        ];
        let job = Job::new(vec![], vec!["cargo".into()], &image, Limits::DEFAULT);
        assert_eq!(
            job.env,
            [
                "PATH=/usr/local/cargo/bin:/usr/bin",
                "RUSTUP_HOME=/usr/local/rustup",
                "HOME=/work",
                "USER=learner",
                "LANG=C.UTF-8"
            ]
        );
        assert_eq!(job.seconds, Limits::DEFAULT.seconds);
    }

    #[test]
    fn an_image_without_a_path_gets_the_usual_one() {
        let job = Job::new(vec![], vec!["sh".into()], &[], Limits::DEFAULT);
        assert!(
            job.env
                .iter()
                .any(|e| e.starts_with("PATH=/usr/local/sbin"))
        );
    }

    #[test]
    fn the_run_s_own_variables_win_over_the_image_s() {
        let image = [
            "LANG=en_US.UTF-8".to_owned(),
            "USER=root".to_owned(),
            "HOMEDIR=/keep".to_owned(),
            "EMPTY=".to_owned(),
            "A=b=c".to_owned(),
        ];
        let job = Job::new(vec![], vec!["sh".into()], &image, Limits::DEFAULT);
        assert_eq!(
            job.env,
            [
                "HOMEDIR=/keep",
                "EMPTY=",
                "A=b=c",
                "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
                "HOME=/work",
                "USER=learner",
                "LANG=C.UTF-8"
            ]
        );
    }

    #[test]
    fn the_job_takes_the_run_s_seconds() {
        let limits = Limits {
            seconds: 300,
            ..Limits::DEFAULT
        };
        assert_eq!(
            Job::new(vec![], vec!["sh".into()], &[], limits).seconds,
            300
        );
    }

    #[test]
    fn a_job_names_its_resolver_only_when_it_has_one() {
        let mut job = Job::new(
            vec![RunFile {
                path: "main.py".into(),
                contents: "print(1)".into(),
            }],
            vec!["python3".into(), "main.py".into()],
            &[],
            Limits::DEFAULT,
        );
        let json = serde_json::to_value(&job).unwrap();
        assert!(json.get("resolvConf").is_none(), "{json}");
        assert_eq!(serde_json::from_value::<Job>(json).unwrap(), job);

        job.resolv_conf = Some("nameserver 1.1.1.1\n".into());
        let json = serde_json::to_value(&job).unwrap();
        assert_eq!(json["resolvConf"], "nameserver 1.1.1.1\n");
        assert_eq!(json["files"][0]["path"], "main.py");
        assert_eq!(serde_json::from_value::<Job>(json).unwrap(), job);
    }
}
