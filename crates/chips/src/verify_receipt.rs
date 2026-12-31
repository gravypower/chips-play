//! `chips verify-receipt`: who signed a receipt.

use crate::{files, words};
use chips_core::{No, Signature, Signers};
use chips_plugin::{Exit, Plugin};
use std::ffi::OsString;
use std::io::{self, Write};

pub struct VerifyReceipt;

impl Plugin for VerifyReceipt {
    fn name(&self) -> &'static str {
        "verify-receipt"
    }

    fn summary(&self) -> &'static str {
        "Say who signed a receipt"
    }

    fn run(&self, args: &[OsString], out: &mut dyn Write, err: &mut dyn Write) -> io::Result<Exit> {
        let usage = "chips verify-receipt <receipt> <signature> <signers>";
        let [receipt, signature, signers] = match words::take(usage, args, out, err)? {
            Ok(words) => words,
            Err(exit) => return Ok(exit),
        };
        let (_, bytes) = files::receipt(receipt)?;
        let signature = files::signature(signature)?;
        let signers = files::signers(signers)?;
        match signer(&bytes, &signature, &signers)? {
            Ok(name) => {
                show(name, &bytes, out)?;
                Ok(Exit::Pass)
            }
            Err(no) => {
                writeln!(err, "chips: {no}")?;
                Ok(Exit::Fail)
            }
        }
    }
}

/// Who signed these bytes, as a receipt.
pub fn signer<'a>(
    receipt: &[u8],
    signature: &Signature,
    signers: &'a Signers,
) -> io::Result<Result<&'a str, No>> {
    let digest = chips_core::hash(signature.hash(), &mut &receipt[..])?;
    Ok(signature.signer(&digest, signers, b"chips-receipt"))
}

/// The output of a yes: the name of the signer, and then each byte of the receipt.
pub fn show(name: &str, receipt: &[u8], out: &mut dyn Write) -> io::Result<()> {
    writeln!(out, "signer: {name}")?;
    out.write_all(receipt)
}
