//! `chips hash`: the fingerprint of a file.

use crate::{files, words};
use chips_plugin::{Exit, Plugin};
use std::ffi::OsString;
use std::io::{self, Write};

pub struct Hash;

impl Plugin for Hash {
    fn name(&self) -> &'static str {
        "hash"
    }

    fn summary(&self) -> &'static str {
        "Print the fingerprint of a file"
    }

    fn run(&self, args: &[OsString], out: &mut dyn Write, err: &mut dyn Write) -> io::Result<Exit> {
        let [file] = match words::take("chips hash <file>", args, out, err)? {
            Ok(words) => words,
            Err(exit) => return Ok(exit),
        };
        writeln!(out, "{}", files::fingerprint(file)?)?;
        Ok(Exit::Pass)
    }
}
