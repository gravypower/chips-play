//! `chips check`: whether a receipt is still true.

use crate::{files, verify_receipt, words};
use chips_core::{Points, agreement};
use chips_plugin::{Exit, Plugin};
use std::ffi::OsString;
use std::io::{self, Write};

pub struct Check;

impl Plugin for Check {
    fn name(&self) -> &'static str {
        "check"
    }

    fn summary(&self) -> &'static str {
        "Say if a receipt is still true"
    }

    fn run(&self, args: &[OsString], out: &mut dyn Write, err: &mut dyn Write) -> io::Result<Exit> {
        let usage = "chips check <requirement> <build> <receipt> <signature> <signers>";
        let [requirement, build, receipt, signature, signers] =
            match words::take(usage, args, out, err)? {
                Ok(words) => words,
                Err(exit) => return Ok(exit),
            };
        let found = files::requirement(requirement)?;
        let (evidence, bytes) = files::receipt(receipt)?;
        let signature = files::signature(signature)?;
        let signers = files::signers(signers)?;
        let build = files::fingerprint(build)?;
        // All five files are read, so from here on the answer is yes or no.
        let signer = verify_receipt::signer(&bytes, &signature, &signers)?;
        let today = Points {
            id: found.requirement.id.as_bytes(),
            requirement_sha256: found.sha256.as_bytes(),
            build_sha256: build.as_bytes(),
        };
        let points = agreement(&evidence.points(), &today, signer.is_ok());
        if let (true, Ok(name)) = (points.is_current(), signer) {
            verify_receipt::show(name, &bytes, out)?;
            return Ok(Exit::Pass);
        }
        if !points.requirement {
            writeln!(
                err,
                "requirement: this is not the requirement of the receipt"
            )?;
        }
        if !points.build {
            writeln!(err, "build: this is not the build of the receipt")?;
        }
        if let Err(no) = signer {
            writeln!(err, "signature: {no}")?;
        }
        Ok(Exit::Fail)
    }
}
