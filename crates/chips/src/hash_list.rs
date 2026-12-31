//! `chips hash-list`: one fingerprint for many files.

use crate::{files, words};
use chips_plugin::{Exit, Plugin};
use std::ffi::OsString;
use std::io::{self, Write};

const USAGE: &str = "chips hash-list <file>...";

pub struct HashList;

impl Plugin for HashList {
    fn name(&self) -> &'static str {
        "hash-list"
    }

    fn summary(&self) -> &'static str {
        "Print one fingerprint for many files"
    }

    fn run(&self, args: &[OsString], out: &mut dyn Write, err: &mut dyn Write) -> io::Result<Exit> {
        if words::is_help(args) {
            writeln!(out, "Usage: {USAGE}")?;
            return Ok(Exit::Pass);
        }
        let names = match sorted_names(args) {
            Ok(names) => names,
            Err(fault) => {
                writeln!(err, "chips: {fault}")?;
                return words::wrong(USAGE, err);
            }
        };
        let mut list = Vec::new();
        for name in names {
            let fingerprint = files::fingerprint(name.as_ref())?;
            // `sorted_names` made a line with this name before, so there is one.
            list.extend(line(&fingerprint, name).ok_or_else(|| io::Error::other(UNCLEAR))?);
        }
        writeln!(out, "{}", chips_core::fingerprint(&mut &list[..])?)?;
        Ok(Exit::Pass)
    }
}

const UNCLEAR: &str = "a name is empty, or has a line end or a '\\' in it";

/// All the names in the order of their bytes, or what is wrong with them. It opens no file.
fn sorted_names(args: &[OsString]) -> Result<Vec<&str>, &'static str> {
    if args.is_empty() {
        return Err("there is no name");
    }
    let mut names = Vec::new();
    for arg in args {
        let name = arg.to_str().ok_or("a name is not UTF-8")?;
        line("", name).ok_or(UNCLEAR)?;
        names.push(name);
    }
    names.sort_unstable();
    if names.windows(2).any(|pair| pair[0] == pair[1]) {
        return Err("a name is there two times");
    }
    Ok(names)
}

fn line(fingerprint: &str, name: &str) -> Option<Vec<u8>> {
    let mut line = vec![0; fingerprint.len() + name.len() + 3];
    let end = chips_core::list_line(fingerprint.as_bytes(), name.as_bytes(), &mut line)?;
    line.truncate(end);
    Some(line)
}
