//! Unpacking image layers into a root directory, in order, with the OCI whiteout rules: a
//! `.wh.name` entry deletes `name` from the layers below, and `.wh..wh..opq` empties its
//! directory of everything the layers below put there.
//!
//! Layers come from the internet, so nothing in one may reach outside the root: paths with
//! `..` are refused, and nothing is written through a symlink.

use std::collections::HashSet;
use std::fs;
use std::io::{self, Read};
use std::path::{Component, Path, PathBuf};
use tar::{Archive, EntryType};

const WHITEOUT: &str = ".wh.";
const OPAQUE: &str = ".wh..wh..opq";

#[derive(Debug)]
pub enum LayerError {
    Io(io::Error),
    /// The entry tries to leave the root or write through a symlink.
    Unsafe(String),
}

impl std::fmt::Display for LayerError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            LayerError::Io(error) => write!(f, "{error}"),
            LayerError::Unsafe(path) => {
                write!(f, "the layer entry {path:?} reaches outside the image")
            }
        }
    }
}

impl std::error::Error for LayerError {}

impl From<io::Error> for LayerError {
    fn from(error: io::Error) -> Self {
        LayerError::Io(error)
    }
}

/// Applies one layer, a tar stream (already decompressed), on top of `root`.
pub fn apply_layer(root: &Path, layer: impl Read) -> Result<(), LayerError> {
    let mut archive = Archive::new(layer);
    // Paths this layer wrote; an opaque marker only empties what lower layers left.
    let mut written: HashSet<PathBuf> = HashSet::new();
    for entry in archive.entries()? {
        let mut entry = entry?;
        let raw = entry.path()?.into_owned();
        let Some(relative) = clean(&raw) else {
            return Err(LayerError::Unsafe(raw.display().to_string()));
        };
        let Some(name) = relative
            .file_name()
            .and_then(|n| n.to_str())
            .map(str::to_owned)
        else {
            continue;
        };
        let parent = relative.parent().unwrap_or(Path::new(""));
        let target_dir = safe_dir(root, parent)?;

        if name == OPAQUE {
            empty_except(&target_dir, &parent.to_path_buf(), &written)?;
            continue;
        }
        if let Some(hidden) = name.strip_prefix(WHITEOUT) {
            remove_any(&target_dir.join(hidden))?;
            continue;
        }

        let target = target_dir.join(&name);
        let mode = entry.header().mode().unwrap_or(0o644) & 0o1777;
        match entry.header().entry_type() {
            EntryType::Directory => {
                if fs::symlink_metadata(&target).is_ok_and(|m| !m.is_dir()) {
                    remove_any(&target)?;
                }
                fs::create_dir_all(&target)?;
                set_mode(&target, mode | 0o700)?;
            }
            EntryType::Regular | EntryType::Continuous => {
                remove_any(&target)?;
                let mut file = fs::File::create(&target)?;
                io::copy(&mut entry, &mut file)?;
                set_mode(&target, mode)?;
            }
            EntryType::Symlink => {
                let link = entry
                    .link_name()?
                    .ok_or_else(|| LayerError::Unsafe(raw.display().to_string()))?;
                remove_any(&target)?;
                symlink(&link, &target)?;
            }
            EntryType::Link => {
                let link = entry
                    .link_name()?
                    .ok_or_else(|| LayerError::Unsafe(raw.display().to_string()))?;
                let Some(source) = clean(&link) else {
                    return Err(LayerError::Unsafe(link.display().to_string()));
                };
                let source = safe_dir(root, source.parent().unwrap_or(Path::new("")))?
                    .join(source.file_name().unwrap_or_default());
                remove_any(&target)?;
                if fs::hard_link(&source, &target).is_err() {
                    fs::copy(&source, &target)?;
                }
            }
            // Devices and pipes mean nothing to a run; the VM's kernel provides /dev.
            _ => continue,
        }
        written.insert(relative);
    }
    Ok(())
}

/// The path as normal components only, or `None` when it climbs out with `..`.
fn clean(path: &Path) -> Option<PathBuf> {
    let mut out = PathBuf::new();
    for component in path.components() {
        match component {
            Component::Normal(part) => out.push(part),
            Component::CurDir | Component::RootDir => {}
            Component::ParentDir | Component::Prefix(_) => return None,
        }
    }
    Some(out)
}

/// `root/relative` as a real directory, created as needed, refusing any symlink on the way.
fn safe_dir(root: &Path, relative: &Path) -> Result<PathBuf, LayerError> {
    let mut dir = root.to_path_buf();
    for part in relative.components() {
        dir.push(part);
        match fs::symlink_metadata(&dir) {
            Ok(meta) if meta.file_type().is_symlink() => {
                return Err(LayerError::Unsafe(relative.display().to_string()));
            }
            Ok(meta) if meta.is_dir() => {}
            Ok(_) => {
                fs::remove_file(&dir)?;
                fs::create_dir(&dir)?;
            }
            Err(_) => fs::create_dir(&dir)?,
        }
    }
    Ok(dir)
}

fn empty_except(dir: &Path, relative: &Path, written: &HashSet<PathBuf>) -> io::Result<()> {
    let Ok(entries) = fs::read_dir(dir) else {
        return Ok(());
    };
    for entry in entries {
        let entry = entry?;
        if !written.contains(&relative.join(entry.file_name())) {
            remove_any(&entry.path())?;
        }
    }
    Ok(())
}

fn remove_any(path: &Path) -> io::Result<()> {
    match fs::symlink_metadata(path) {
        Ok(meta) if meta.is_dir() => fs::remove_dir_all(path),
        Ok(_) => fs::remove_file(path),
        Err(error) if error.kind() == io::ErrorKind::NotFound => Ok(()),
        Err(error) => Err(error),
    }
}

#[cfg(unix)]
fn set_mode(path: &Path, mode: u32) -> io::Result<()> {
    use std::os::unix::fs::PermissionsExt;
    fs::set_permissions(path, fs::Permissions::from_mode(mode))
}

#[cfg(not(unix))]
fn set_mode(_path: &Path, _mode: u32) -> io::Result<()> {
    Ok(())
}

#[cfg(unix)]
fn symlink(link: &Path, target: &Path) -> io::Result<()> {
    std::os::unix::fs::symlink(link, target)
}

#[cfg(not(unix))]
fn symlink(_link: &Path, _target: &Path) -> io::Result<()> {
    Err(io::Error::new(
        io::ErrorKind::Unsupported,
        "image roots are unpacked inside Linux on this system",
    ))
}

#[cfg(test)]
mod tests {
    use super::*;
    use tar::{Builder, Header};

    enum Item<'a> {
        Dir(&'a str),
        File(&'a str, &'a str),
        Link(&'a str, &'a str),
        Hard(&'a str, &'a str),
    }

    fn layer(items: &[Item]) -> Vec<u8> {
        let mut builder = Builder::new(Vec::new());
        for item in items {
            let mut header = Header::new_gnu();
            match item {
                Item::Dir(path) => {
                    header.set_entry_type(EntryType::Directory);
                    header.set_mode(0o755);
                    header.set_size(0);
                    builder.append_data(&mut header, path, io::empty()).unwrap();
                }
                Item::File(path, contents) => {
                    header.set_mode(0o4755);
                    header.set_size(contents.len() as u64);
                    builder
                        .append_data(&mut header, path, contents.as_bytes())
                        .unwrap();
                }
                Item::Link(path, to) => {
                    header.set_entry_type(EntryType::Symlink);
                    header.set_size(0);
                    builder.append_link(&mut header, path, to).unwrap();
                }
                Item::Hard(path, to) => {
                    header.set_entry_type(EntryType::Link);
                    header.set_size(0);
                    builder.append_link(&mut header, path, to).unwrap();
                }
            }
        }
        builder.into_inner().unwrap()
    }

    /// Writes a raw entry whose path the tar builder itself would refuse.
    fn raw_layer(path: &str) -> Vec<u8> {
        let mut header = Header::new_old();
        header.as_old_mut().name[..path.len()].copy_from_slice(path.as_bytes());
        header.set_mode(0o644);
        header.set_size(1);
        header.set_cksum();
        let mut bytes = header.as_bytes().to_vec();
        bytes.extend_from_slice(&[b'x'; 512]);
        bytes.extend_from_slice(&[0; 1024]);
        bytes
    }

    fn read(root: &Path, path: &str) -> Option<String> {
        fs::read_to_string(root.join(path)).ok()
    }

    #[test]
    fn layers_stack_and_whiteouts_delete_from_below() {
        let root = tempfile::tempdir().unwrap();
        apply_layer(
            root.path(),
            &layer(&[
                Item::Dir("etc"),
                Item::File("etc/a", "1"),
                Item::File("etc/b", "2"),
                Item::File("usr/bin/tool", "t"),
            ])[..],
        )
        .unwrap();
        apply_layer(
            root.path(),
            &layer(&[
                Item::File("etc/.wh.a", ""),
                Item::File("etc/b", "changed"),
                Item::File("usr/.wh.bin", ""),
            ])[..],
        )
        .unwrap();
        assert_eq!(read(root.path(), "etc/a"), None);
        assert_eq!(read(root.path(), "etc/b").as_deref(), Some("changed"));
        assert!(!root.path().join("usr/bin").exists());
    }

    #[test]
    fn an_opaque_directory_keeps_only_its_own_layer() {
        let root = tempfile::tempdir().unwrap();
        apply_layer(
            root.path(),
            &layer(&[Item::File("opt/old", "o"), Item::File("opt/sub/deep", "d")])[..],
        )
        .unwrap();
        apply_layer(
            root.path(),
            &layer(&[
                Item::Dir("opt"),
                Item::File("opt/new", "n"),
                Item::File("opt/.wh..wh..opq", ""),
            ])[..],
        )
        .unwrap();
        assert_eq!(read(root.path(), "opt/new").as_deref(), Some("n"));
        assert_eq!(read(root.path(), "opt/old"), None);
        assert!(!root.path().join("opt/sub").exists());
    }

    #[test]
    fn links_are_kept_and_setuid_bits_dropped() {
        let root = tempfile::tempdir().unwrap();
        apply_layer(
            root.path(),
            &layer(&[
                Item::File("usr/bin/python3.13", "py"),
                Item::Link("usr/bin/python3", "python3.13"),
                Item::Link("bin", "usr/bin"),
                Item::Hard("usr/bin/py", "usr/bin/python3.13"),
            ])[..],
        )
        .unwrap();
        assert_eq!(
            fs::read_link(root.path().join("usr/bin/python3")).unwrap(),
            Path::new("python3.13")
        );
        assert_eq!(
            fs::read_link(root.path().join("bin")).unwrap(),
            Path::new("usr/bin")
        );
        assert_eq!(read(root.path(), "usr/bin/py").as_deref(), Some("py"));
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            assert_eq!(
                fs::metadata(root.path().join("usr/bin/python3.13"))
                    .unwrap()
                    .permissions()
                    .mode()
                    & 0o7777,
                0o755
            );
        }
    }

    #[test]
    fn nothing_escapes_the_root() {
        let outside = tempfile::tempdir().unwrap();
        let root = tempfile::tempdir().unwrap();
        assert!(matches!(
            apply_layer(root.path(), &raw_layer("../escaped")[..]),
            Err(LayerError::Unsafe(_))
        ));
        // A symlink planted in one layer cannot carry a later write outside.
        apply_layer(
            root.path(),
            &layer(&[Item::Link("trap", outside.path().to_str().unwrap())])[..],
        )
        .unwrap();
        let result = apply_layer(root.path(), &layer(&[Item::File("trap/owned", "x")])[..]);
        assert!(matches!(result, Err(LayerError::Unsafe(_))), "{result:?}");
        assert!(matches!(
            apply_layer(
                root.path(),
                &layer(&[Item::Hard("stolen", "../../etc/passwd")])[..]
            ),
            Err(LayerError::Unsafe(_))
        ));
        assert_eq!(fs::read_dir(outside.path()).unwrap().count(), 0);
        assert!(!root.path().parent().unwrap().join("escaped").exists());
    }
}
