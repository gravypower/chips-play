//! The words after the name of a command.

use chips_plugin::Exit;
use std::ffi::OsString;
use std::io::{self, Write};

/// Whether the person asks for help. A file with this name is `./--help`.
pub fn is_help(args: &[OsString]) -> bool {
    matches!(args, [word] if word == "--help")
}

/// The `N` words of a command. If they are not there, it shows the usage and gives the exit.
pub fn take<'a, const N: usize>(
    usage: &str,
    args: &'a [OsString],
    out: &mut dyn Write,
    err: &mut dyn Write,
) -> io::Result<Result<&'a [OsString; N], Exit>> {
    if is_help(args) {
        writeln!(out, "Usage: {usage}")?;
        return Ok(Err(Exit::Pass));
    }
    match args.try_into() {
        Ok(words) => Ok(Ok(words)),
        Err(_) => wrong(usage, err).map(Err),
    }
}

/// Shows the usage, because the command line is wrong.
pub fn wrong(usage: &str, err: &mut dyn Write) -> io::Result<Exit> {
    writeln!(err, "Usage: {usage}")?;
    Ok(Exit::Usage)
}
