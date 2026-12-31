//! The only code of chips that opens a file. Each function opens a name one time and reads it one
//! time. Each error names the file, so it is the message for the person.

use chips_core::{
    Digest, Evidence, HashName, RECEIPT_LINE, Refused, Requirement, SMALL, Signature, Signers,
};
use std::ffi::OsStr;
use std::fs::{File, OpenOptions};
use std::io::{self, Read};

/// A requirement and its fingerprint, from the same bytes.
pub struct ReadRequirement {
    pub requirement: Requirement,
    pub sha256: String,
}

pub fn requirement(name: &OsStr) -> io::Result<ReadRequirement> {
    let bytes = small(name, SMALL)?;
    let requirement = Requirement::read(&bytes).map_err(|e| refused(name, &e))?;
    Ok(ReadRequirement {
        requirement,
        sha256: chips_core::fingerprint(&mut &bytes[..])?,
    })
}

/// Evidence, and the bytes that it comes from.
pub fn evidence(name: &OsStr) -> io::Result<(Evidence, Vec<u8>)> {
    let bytes = small(name, SMALL)?;
    let evidence = Evidence::read(&bytes).map_err(|e| refused(name, &e))?;
    Ok((evidence, bytes))
}

/// A receipt, and the bytes that it comes from. The check and the output use the same bytes.
pub fn receipt(name: &OsStr) -> io::Result<(Evidence, Vec<u8>)> {
    let bytes = small(name, SMALL + RECEIPT_LINE.len())?;
    let evidence = Evidence::read_receipt(&bytes).map_err(|e| refused(name, &e))?;
    Ok((evidence, bytes))
}

pub fn signature(name: &OsStr) -> io::Result<Signature> {
    Signature::read(&small(name, SMALL)?).map_err(|e| refused(name, &e))
}

pub fn signers(name: &OsStr) -> io::Result<Signers> {
    Signers::read(&small(name, SMALL)?).map_err(|e| refused(name, &e))
}

/// The fingerprint of a file of any size.
pub fn fingerprint(name: &OsStr) -> io::Result<String> {
    chips_core::fingerprint(&mut open(name)?).map_err(|e| unreadable(name, &e))
}

/// The hash of a file of any size.
pub fn hash(kind: HashName, name: &OsStr) -> io::Result<Digest> {
    chips_core::hash(kind, &mut open(name)?).map_err(|e| unreadable(name, &e))
}

/// Reads a small file. It stops after the limit and one byte more, so a large file costs no memory.
/// The reader of the document then refuses it.
fn small(name: &OsStr, limit: usize) -> io::Result<Vec<u8>> {
    let mut bytes = Vec::new();
    let mut file = open(name)?.take(limit as u64 + 1);
    file.read_to_end(&mut bytes)
        .map_err(|e| unreadable(name, &e))?;
    Ok(bytes)
}

/// Opens a regular file, or a link to one.
fn open(name: &OsStr) -> io::Result<File> {
    let file = open_now(name).map_err(|e| unreadable(name, &e))?;
    // This asks the open file, so nobody can put another file there in between.
    if !file.metadata().map_err(|e| unreadable(name, &e))?.is_file() {
        return Err(unreadable(name, &not_regular()));
    }
    Ok(file)
}

fn not_regular() -> io::Error {
    io::Error::other("it is not a regular file")
}

/// Opens a file and does not wait for the other end of a pipe.
#[cfg(unix)]
fn open_now(name: &OsStr) -> io::Result<File> {
    use std::os::unix::fs::OpenOptionsExt;
    OpenOptions::new()
        .read(true)
        .custom_flags(libc::O_NONBLOCK)
        .open(name)
}

/// Opens a file. It looks at the name first, because to open a pipe can take forever.
#[cfg(not(unix))]
fn open_now(name: &OsStr) -> io::Result<File> {
    if !std::fs::metadata(name)?.is_file() {
        return Err(not_regular());
    }
    OpenOptions::new().read(true).open(name)
}

fn unreadable(name: &OsStr, e: &io::Error) -> io::Error {
    io::Error::new(e.kind(), format!("{}: {e}", name.display()))
}

/// `<file>:<line>: <reason>`, or `<file>: <reason>`.
fn refused(name: &OsStr, e: &Refused) -> io::Error {
    let space = if e.line.is_some() { "" } else { " " };
    io::Error::new(
        io::ErrorKind::InvalidData,
        format!("{}:{space}{e}", name.display()),
    )
}
