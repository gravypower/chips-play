//! `chips evidence`: writes an item of evidence.

use crate::{files, words};
use chips_plugin::{Exit, Plugin};
use std::ffi::{OsStr, OsString};
use std::io::{self, Write};

const USAGE: &str = "chips evidence <requirement> <build> <verdict> <tool> <tool-version>";

pub struct Evidence;

impl Plugin for Evidence {
    fn name(&self) -> &'static str {
        "evidence"
    }

    fn summary(&self) -> &'static str {
        "Write an item of evidence"
    }

    fn run(&self, args: &[OsString], out: &mut dyn Write, err: &mut dyn Write) -> io::Result<Exit> {
        let [requirement, build, verdict, tool, tool_version] =
            match words::take(USAGE, args, out, err)? {
                Ok(words) => words,
                Err(exit) => return Ok(exit),
            };
        let (passed, tool, tool_version) = match values(verdict, tool, tool_version) {
            Ok(values) => values,
            Err(fault) => {
                writeln!(err, "{fault}")?;
                return Ok(Exit::Usage);
            }
        };
        let found = files::requirement(requirement)?;
        let evidence = chips_core::Evidence {
            requirement: found.requirement.id,
            requirement_sha256: found.sha256,
            build_sha256: files::fingerprint(build)?,
            passed,
            tool,
            tool_version,
        };
        let lines = evidence
            .write()
            .ok_or_else(|| io::Error::other("a value cannot be on a line"))?;
        out.write_all(&lines)?;
        Ok(Exit::Pass)
    }
}

/// The three values of the command line, or what is wrong with the first wrong one.
fn values(
    verdict: &OsStr,
    tool: &OsStr,
    tool_version: &OsStr,
) -> Result<(bool, String, String), String> {
    let passed = match verdict.to_str() {
        Some("pass") => true,
        Some("fail") => false,
        _ => return Err("verdict: it is not 'pass' or 'fail'".into()),
    };
    Ok((
        passed,
        plain("tool", tool)?,
        plain("tool-version", tool_version)?,
    ))
}

fn plain(name: &str, value: &OsStr) -> Result<String, String> {
    let value = value
        .to_str()
        .ok_or_else(|| format!("{name}: it is not UTF-8"))?;
    match chips_core::plain_fault(value.as_bytes()) {
        Some(fault) => Err(format!("{name}: {fault}")),
        None => Ok(value.into()),
    }
}
