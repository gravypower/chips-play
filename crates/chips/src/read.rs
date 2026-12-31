//! `chips read`: the id and the title of a requirement.

use crate::{files, words};
use chips_plugin::{Exit, Plugin};
use std::ffi::OsString;
use std::io::{self, Write};

pub struct Read;

impl Plugin for Read {
    fn name(&self) -> &'static str {
        "read"
    }

    fn summary(&self) -> &'static str {
        "Print the id and the title of a requirement"
    }

    fn run(&self, args: &[OsString], out: &mut dyn Write, err: &mut dyn Write) -> io::Result<Exit> {
        let [file] = match words::take("chips read <file>", args, out, err)? {
            Ok(words) => words,
            Err(exit) => return Ok(exit),
        };
        let found = files::requirement(file)?.requirement;
        writeln!(out, "{}  {}", found.id, found.title)?;
        Ok(Exit::Pass)
    }
}
