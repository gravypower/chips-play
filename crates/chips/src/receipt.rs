//! `chips receipt`: writes a receipt when the requirement, the build and the verdict agree.

use crate::{files, words};
use chips_core::{Points, RECEIPT_LINE, agreement};
use chips_plugin::{Exit, Plugin};
use std::ffi::OsString;
use std::io::{self, Write};

pub struct Receipt;

impl Plugin for Receipt {
    fn name(&self) -> &'static str {
        "receipt"
    }

    fn summary(&self) -> &'static str {
        "Write a receipt when all three agree"
    }

    fn run(&self, args: &[OsString], out: &mut dyn Write, err: &mut dyn Write) -> io::Result<Exit> {
        let usage = "chips receipt <requirement> <build> <evidence>";
        let [requirement, build, evidence] = match words::take(usage, args, out, err)? {
            Ok(words) => words,
            Err(exit) => return Ok(exit),
        };
        let found = files::requirement(requirement)?;
        let (evidence, bytes) = files::evidence(evidence)?;
        let build = files::fingerprint(build)?;
        let today = Points {
            id: found.requirement.id.as_bytes(),
            requirement_sha256: found.sha256.as_bytes(),
            build_sha256: build.as_bytes(),
        };
        // A receipt has no signature yet, so that point says nothing here.
        let points = agreement(&evidence.points(), &today, true);
        if points.is_current() && evidence.passed {
            out.write_all(&[RECEIPT_LINE, &bytes].concat())?;
            return Ok(Exit::Pass);
        }
        if !points.requirement {
            writeln!(err, "requirement: the evidence is for another requirement")?;
        }
        if !points.build {
            writeln!(err, "build: the evidence is for another build")?;
        }
        if !evidence.passed {
            writeln!(err, "verdict: the evidence says 'fail'")?;
        }
        Ok(Exit::Fail)
    }
}
