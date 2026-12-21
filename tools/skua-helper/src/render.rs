//! One reviewed theme per invocation, on stdin. Stage declarative templates
//! and both Skua files before replacing anything. Exit 3 delegates non-file
//! jobs (commands, plugins, custom settings) to Matugen as usual, exactly once.
use crate::protocol::hello;
use serde::Deserialize;
use serde_json::Value;
use std::{
    env, fs,
    io::{self, Write},
    path::{Path, PathBuf},
    process::{Command, ExitCode},
};
use tempfile::{tempdir, NamedTempFile};

type Result<T, E = Box<dyn std::error::Error>> = std::result::Result<T, E>;

#[derive(Deserialize)]
struct Theme {
    state: PathBuf,
    document: Value,
    palette: Value,
}

fn expand(home: &Path, path: &str) -> PathBuf {
    path.strip_prefix("~/")
        .map_or_else(|| PathBuf::from(path), |p| home.join(p))
}

// Never run user commands in the staging directory. Preserve the original
// template extension (some renderers use it to choose the output format).
fn stage(
    config: &str,
    home: &Path,
    dir: &Path,
    document: &Path,
) -> Result<Option<Vec<(PathBuf, PathBuf)>>> {
    let mut table: toml::Table = toml::from_str(config)?;
    if table.keys().any(|k| k != "config" && k != "templates")
        || table
            .get("config")
            .and_then(toml::Value::as_table)
            .is_none_or(|t| !t.is_empty())
    {
        return Ok(None);
    }
    let Some(templates) = table
        .get_mut("templates")
        .and_then(toml::Value::as_table_mut)
    else {
        return Ok(None);
    };
    let mut moves = Vec::new();
    for (i, (_, entry)) in templates.iter_mut().enumerate() {
        let Some(t) = entry.as_table_mut() else {
            return Ok(None);
        };
        if t.len() != 2 {
            return Ok(None);
        }
        for key in ["input_path", "output_path"] {
            let Some(raw) = t.get(key).and_then(toml::Value::as_str) else {
                return Ok(None);
            };
            let mut path = expand(home, raw);
            if !path.is_absolute() {
                return Ok(None);
            }
            if key == "output_path" {
                let staged = dir.join(format!(
                    "{i}-{}",
                    path.file_name()
                        .ok_or("empty output name")?
                        .to_string_lossy()
                ));
                moves.push((staged.clone(), path));
                path = staged;
            }
            t.insert(
                key.into(),
                toml::Value::String(path.to_str().ok_or("non-UTF8 path")?.to_owned()),
            );
        }
    }
    let scratch = dir.join("config.toml");
    fs::write(&scratch, toml::to_string(&table)?)?;
    let result = Command::new("matugen")
        .arg("json")
        .arg(document)
        .arg("-c")
        .arg(scratch)
        .output()?;
    if !result.status.success() {
        return Err(format!("Matugen: {}", String::from_utf8_lossy(&result.stderr)).into());
    }
    Ok(Some(moves))
}

// Tempfiles beside each target work across filesystems. A rendering error,
// unreadable input or unwritable folder leaves the old files in place. Each
// rename is atomic, not the whole set; retain backups for a failed rename.
fn install(moves: Vec<(PathBuf, PathBuf)>) -> Result<()> {
    let mut batch = Vec::new();
    for (src, target) in moves {
        let dest = if target.is_symlink() {
            target.canonicalize()?
        } else {
            target
        };
        let parent = dest.parent().ok_or("no output directory")?;
        fs::create_dir_all(parent)?;
        let mut fresh = NamedTempFile::new_in(parent)?;
        io::copy(&mut fs::File::open(src)?, fresh.as_file_mut())?;
        fresh.flush()?;
        let backup = if dest.try_exists()? {
            let info = fs::metadata(&dest)?;
            if !info.is_file() || info.permissions().readonly() {
                return Err(format!("Cannot replace {}", dest.display()).into());
            }
            fresh.as_file().set_permissions(info.permissions())?;
            let old = NamedTempFile::new_in(parent)?;
            fs::copy(&dest, old.path())?;
            Some(old)
        } else {
            None
        };
        batch.push((dest, fresh, backup));
    }
    for (i, (dest, fresh, _)) in batch.iter().enumerate() {
        if let Err(err) = fs::rename(fresh.path(), dest) {
            for (path, _, old) in batch[..i].iter().rev() {
                let restore = match old {
                    Some(f) => fs::rename(f.path(), path),
                    None => fs::remove_file(path),
                };
                if let Err(e) = restore {
                    eprintln!("Could not restore {}: {e}", path.display());
                }
            }
            return Err(err.into());
        }
    }
    Ok(())
}

fn render() -> Result<ExitCode> {
    let mut input = String::new();
    io::stdin().read_line(&mut input)?;
    let theme: Theme = serde_json::from_str(&input)?;
    let home = PathBuf::from(env::var_os("HOME").ok_or("HOME not set")?);
    let config = env::var_os("XDG_CONFIG_HOME")
        .filter(|p| !p.is_empty())
        .map_or_else(|| home.join(".config"), PathBuf::from)
        .join("matugen/config.toml");
    let tmp = tempdir()?;
    let doc = tmp.path().join("colors.json");
    let palette = tmp.path().join("palette.json");
    fs::write(&doc, serde_json::to_vec_pretty(&theme.document)?)?;
    fs::write(&palette, serde_json::to_vec_pretty(&theme.palette)?)?;
    let mut outputs = if config.try_exists()? {
        let Some(files) = stage(&fs::read_to_string(config)?, &home, tmp.path(), &doc)? else {
            return Ok(ExitCode::from(3));
        };
        files
    } else {
        Vec::new()
    };
    outputs.push((doc, theme.state.join("colors.json")));
    outputs.push((palette, theme.state.join("palette.json")));
    install(outputs)?;
    Ok(ExitCode::SUCCESS)
}

pub fn run() -> ExitCode {
    hello("render");
    render().unwrap_or_else(|err| {
        eprintln!("Could not install theme: {err}");
        ExitCode::FAILURE
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn missing_last_output_keeps_previous_theme() {
        let dir = tempdir().unwrap();
        let target = dir.path().join("current");
        let new = dir.path().join("new");
        fs::write(&target, "old").unwrap();
        fs::write(&new, "fresh").unwrap();
        assert!(install(vec![
            (new, target.clone()),
            (dir.path().join("missing"), dir.path().join("last"))
        ])
        .is_err());
        assert_eq!(fs::read_to_string(target).unwrap(), "old");
    }
}
