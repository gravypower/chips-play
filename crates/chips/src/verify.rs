//! `chips verify`: who signed a file.

use crate::{files, words};
use chips_plugin::{Exit, Plugin};
use std::ffi::OsString;
use std::io::{self, Write};

const USAGE: &str = "chips verify <file> <signature> <signers> <purpose>";

pub struct Verify;

impl Plugin for Verify {
    fn name(&self) -> &'static str {
        "verify"
    }

    fn summary(&self) -> &'static str {
        "Say who signed a file"
    }

    fn run(&self, args: &[OsString], out: &mut dyn Write, err: &mut dyn Write) -> io::Result<Exit> {
        let [file, signature, signers, purpose] = match words::take(USAGE, args, out, err)? {
            Ok(words) => words,
            Err(exit) => return Ok(exit),
        };
        if purpose.is_empty() {
            return words::wrong(USAGE, err);
        }
        let signature = files::signature(signature)?;
        let signers = files::signers(signers)?;
        let digest = files::hash(signature.hash(), file)?;
        match signature.signer(&digest, &signers, purpose.as_encoded_bytes()) {
            Ok(name) => {
                writeln!(out, "{name}")?;
                Ok(Exit::Pass)
            }
            Err(no) => {
                writeln!(err, "chips: {no}")?;
                Ok(Exit::Fail)
            }
        }
    }
}
