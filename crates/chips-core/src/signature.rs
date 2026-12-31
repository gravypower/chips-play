use crate::{HashName, Refused, SMALL, Signers, next_line};
use ed25519_dalek::VerifyingKey;
use std::fmt;

const FIRST_LINE: &[u8] = b"-----BEGIN SSH SIGNATURE-----";
const LAST_LINE: &[u8] = b"-----END SSH SIGNATURE-----";

/// One SSH signature, as `ssh-keygen -Y sign` makes it. It is only read, and not checked.
#[derive(Clone, Debug)]
pub struct Signature {
    key: [u8; 32],
    purpose: Vec<u8>,
    hash: HashName,
    signature: [u8; 64],
}

/// The reason for a "no" about a signature.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum No {
    /// The signature has another purpose.
    AnotherPurpose,
    /// Nobody in the list has this key.
    UnknownKey,
    /// The key did not sign these bytes.
    NotGood,
}

impl fmt::Display for No {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            No::AnotherPurpose => "the signature is for another purpose",
            No::UnknownKey => "the key of the signature is not in the list of signers",
            No::NotGood => "the signature is not good for these bytes",
        })
    }
}

impl Signature {
    /// Reads a signature file.
    ///
    /// # Errors
    ///
    /// The file does not have exactly one clear signature.
    pub fn read(file: &[u8]) -> Result<Signature, Refused> {
        if file.len() > SMALL {
            return Err(Refused::all("it is too large"));
        }
        let Some((FIRST_LINE, mut rest)) = next_line(file) else {
            return Err(Refused::all("the first line is not that of a signature"));
        };
        let mut base64 = Vec::new();
        loop {
            let Some((line, after)) = next_line(rest) else {
                return Err(Refused::all("the last line of a signature is missing"));
            };
            rest = after;
            if line == LAST_LINE {
                break;
            }
            if line.is_empty() {
                return Err(Refused::all("it has an empty line"));
            }
            base64.extend_from_slice(line);
        }
        if !rest.is_empty() {
            return Err(Refused::all("there is text after the signature"));
        }
        Signature::from_bytes(&undo_base64(&base64)?)
    }

    fn from_bytes(bytes: &[u8]) -> Result<Signature, Refused> {
        let mut rest = bytes
            .strip_prefix(b"SSHSIG\x00\x00\x00\x01")
            .ok_or_else(|| Refused::all("it is not an SSH signature of version 1"))?;
        let key = two_texts(take_text(&mut rest)?)?;
        let purpose = take_text(&mut rest)?.to_vec();
        if !take_text(&mut rest)?.is_empty() {
            return Err(Refused::all("the reserved part is not empty"));
        }
        let hash = match take_text(&mut rest)? {
            b"sha256" => HashName::Sha256,
            b"sha512" => HashName::Sha512,
            _ => return Err(Refused::all("the hash is not sha256 or sha512")),
        };
        let signature = two_texts(take_text(&mut rest)?)?;
        if !rest.is_empty() {
            return Err(Refused::all("there are bytes after the last part"));
        }
        Ok(Signature {
            key,
            purpose,
            hash,
            signature,
        })
    }

    /// The hash of the signed file that this signature needs.
    pub fn hash(&self) -> HashName {
        self.hash
    }

    /// The name of the person who signed, as the list has it. This is the one place that says yes to
    /// a signature. `digest` is the hash of the file, of the kind that [`Signature::hash`] says.
    ///
    /// # Errors
    ///
    /// The reason for a "no".
    pub fn signer<'a>(
        &self,
        digest: &[u8],
        signers: &'a Signers,
        purpose: &[u8],
    ) -> Result<&'a str, No> {
        if self.purpose != purpose {
            return Err(No::AnotherPurpose);
        }
        let name = signers.name_of(&self.key).ok_or(No::UnknownKey)?;
        let key = VerifyingKey::from_bytes(&self.key).map_err(|_| No::NotGood)?;
        // The strict check. The other one accepts signatures that `ssh-keygen` refuses.
        key.verify_strict(
            &signed_bytes(purpose, self.hash, digest),
            &ed25519_dalek::Signature::from_bytes(&self.signature),
        )
        .map_err(|_| No::NotGood)?;
        Ok(name)
    }
}

/// The bytes that the person signed for a file with this hash.
fn signed_bytes(purpose: &[u8], hash: HashName, digest: &[u8]) -> Vec<u8> {
    let hash_name: &[u8] = match hash {
        HashName::Sha256 => b"sha256",
        HashName::Sha512 => b"sha512",
    };
    let mut bytes = b"SSHSIG".to_vec();
    for text in [purpose, b"", hash_name, digest] {
        // A text comes from the command line or is a hash, so its length is always small enough.
        bytes.extend_from_slice(&(text.len() as u32).to_be_bytes());
        bytes.extend_from_slice(text);
    }
    bytes
}

/// Takes one text of the SSH format: its length in four bytes, the largest first, and its bytes.
fn take_text<'a>(rest: &mut &'a [u8]) -> Result<&'a [u8], Refused> {
    let cut_off = || Refused::all("a part is cut off");
    let (length, after) = rest.split_first_chunk::<4>().ok_or_else(cut_off)?;
    let length = usize::try_from(u32::from_be_bytes(*length)).map_err(|_| cut_off())?;
    let (text, after) = after.split_at_checked(length).ok_or_else(cut_off)?;
    *rest = after;
    Ok(text)
}

/// Two texts, `ssh-ed25519` and `N` bytes, with nothing after them.
fn two_texts<const N: usize>(mut bytes: &[u8]) -> Result<[u8; N], Refused> {
    if take_text(&mut bytes)? != b"ssh-ed25519" {
        return Err(Refused::all("the type is not ssh-ed25519"));
    }
    let value = take_text(&mut bytes)?;
    if !bytes.is_empty() {
        return Err(Refused::all(
            "there are bytes after the key or the signature",
        ));
    }
    value
        .try_into()
        .map_err(|_| Refused::all("the key or the signature has a wrong length"))
}

/// Reads a key in base64, as a list of signers has it.
pub(crate) fn read_key(base64: &[u8]) -> Result<[u8; 32], Refused> {
    two_texts(&undo_base64(base64)?)
}

/// Undoes base64. It needs its `=`, has no other character, and its unused bits are 0.
fn undo_base64(text: &[u8]) -> Result<Vec<u8>, Refused> {
    let wrong = || Refused::all("the base64 is wrong");
    let padding = text.iter().rev().take_while(|byte| **byte == b'=').count();
    if text.is_empty() || !text.len().is_multiple_of(4) || padding > 2 {
        return Err(wrong());
    }
    let mut bytes = Vec::with_capacity(text.len() / 4 * 3);
    // `bits` holds the last `count` bits that are not in a byte yet.
    let (mut bits, mut count) = (0u32, 0);
    for byte in &text[..text.len() - padding] {
        let value = match byte {
            b'A'..=b'Z' => byte - b'A',
            b'a'..=b'z' => byte - b'a' + 26,
            b'0'..=b'9' => byte - b'0' + 52,
            b'+' => 62,
            b'/' => 63,
            _ => return Err(wrong()),
        };
        bits = bits << 6 | u32::from(value);
        count += 6;
        if count >= 8 {
            count -= 8;
            bytes.push((bits >> count) as u8);
            bits &= (1 << count) - 1;
        }
    }
    if bits == 0 { Ok(bytes) } else { Err(wrong()) }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn base64_has_one_form() {
        for (text, bytes) in [
            ("QQ==", &b"A"[..]),
            ("QUI=", b"AB"),
            ("QUJD", b"ABC"),
            ("+/+/", b"\xfb\xff\xbf"),
        ] {
            assert_eq!(undo_base64(text.as_bytes()).unwrap(), bytes, "{text}");
        }
        for text in [
            "", "QQ", "QQ=", "QR==", "QUJ=", "Q===", "====", "Q Q=", "QQ==QQ==", "QQ_=", "QQ=A",
        ] {
            assert!(undo_base64(text.as_bytes()).is_err(), "{text}");
        }
    }

    #[test]
    fn the_signed_bytes_have_the_form_of_openssh() {
        let expected = b"SSHSIG\0\0\0\x01g\0\0\0\0\0\0\0\x06sha256\0\0\0\x02ab";
        assert_eq!(signed_bytes(b"g", HashName::Sha256, b"ab"), expected);
    }

    #[test]
    fn a_length_past_the_end_is_cut_off() {
        assert!(take_text(&mut &b"\xff\xff\xff\xffabc"[..]).is_err());
        assert!(take_text(&mut &b"\0\0\0"[..]).is_err());
    }
}
