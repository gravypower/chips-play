//! The core of chips.
//!
//! The core hashes, checks a signature, reads a requirement, and ties an item of evidence to a
//! build. It is small enough to read each line once. It prints nothing, opens no file, reads no
//! command line, starts no AI and knows no plugin.
//!
//! Some functions are plain loops that go one byte at a time. Kani proves something about each of
//! them, and it cannot follow other code in a useful time. `PROOF.md` in the folder of the day says
//! what.

mod agreement;
mod evidence;
mod hash;
mod list;
mod plain;
mod requirement;
mod signature;
mod signers;

pub use agreement::{Agreement, Points, agreement};
pub use evidence::{Evidence, RECEIPT_LINE, evidence_line, evidence_value};
pub use hash::{Digest, HashName, fingerprint, hash};
pub use list::list_line;
pub use plain::plain_fault;
pub use requirement::{HeaderLine, Requirement, header_line, next_line};
pub use signature::{No, Signature};
pub use signers::Signers;

use std::fmt;

/// The most bytes of a requirement, of evidence, of a signature file and of a list of signers.
pub const SMALL: usize = 1024 * 1024;

/// Why chips refuses a document.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Refused {
    /// The number of the first wrong line, or nothing when the reason is about the full document.
    pub line: Option<usize>,
    /// The reason, for a person.
    pub reason: String,
}

impl Refused {
    fn at(line: usize, reason: impl Into<String>) -> Refused {
        Refused {
            line: Some(line),
            reason: reason.into(),
        }
    }

    fn all(reason: impl Into<String>) -> Refused {
        Refused {
            line: None,
            reason: reason.into(),
        }
    }
}

/// `<line>: <reason>`, or only the reason.
impl fmt::Display for Refused {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        if let Some(line) = self.line {
            write!(f, "{line}: ")?;
        }
        f.write_str(&self.reason)
    }
}

impl std::error::Error for Refused {}

/// Checks the size and the UTF-8 of a full document. This comes before chips reads a line.
fn document(bytes: &[u8], limit: usize) -> Result<(), Refused> {
    if bytes.len() > limit {
        return Err(Refused::all("it is too large"));
    }
    std::str::from_utf8(bytes).map_err(|_| Refused::all("it is not UTF-8"))?;
    Ok(())
}

/// A part of a document as text. [`document`] checked the UTF-8 before.
fn text(bytes: &[u8]) -> Result<String, Refused> {
    String::from_utf8(bytes.to_vec()).map_err(|_| Refused::all("it is not UTF-8"))
}
