use sha2::{Digest as _, Sha256, Sha512};
use std::io::{self, Read};

/// The two hashes that an SSH signature can name.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum HashName {
    /// SHA-256, the hash of a fingerprint.
    Sha256,
    /// SHA-512, the hash that `ssh-keygen` takes when nobody asks for another one.
    Sha512,
}

/// The bytes of a hash: 32 for SHA-256, and 64 for SHA-512.
pub type Digest = Vec<u8>;

/// Hashes all that the reader gives, piece by piece. So the size does not matter.
///
/// # Errors
///
/// The error of the reader.
pub fn hash(name: HashName, reader: &mut dyn Read) -> io::Result<Digest> {
    match name {
        HashName::Sha256 => hash_with(Sha256::new(), reader),
        HashName::Sha512 => hash_with(Sha512::new(), reader),
    }
}

fn hash_with<D: sha2::Digest>(mut state: D, reader: &mut dyn Read) -> io::Result<Digest> {
    let mut piece = vec![0; 128 * 1024];
    loop {
        match reader.read(&mut piece) {
            Ok(0) => return Ok(state.finalize().to_vec()),
            Ok(count) => state.update(&piece[..count]),
            Err(e) if e.kind() == io::ErrorKind::Interrupted => {}
            Err(e) => return Err(e),
        }
    }
}

/// The fingerprint of all that the reader gives: its SHA-256, as 64 characters from `0` to `9` and
/// `a` to `f`.
///
/// # Errors
///
/// The error of the reader.
pub fn fingerprint(reader: &mut dyn Read) -> io::Result<String> {
    let digest = hash(HashName::Sha256, reader)?;
    Ok(digest.iter().map(|byte| format!("{byte:02x}")).collect())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_fingerprint_of_abc_is_that_of_the_standard() {
        let expected = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad";
        assert_eq!(fingerprint(&mut &b"abc"[..]).unwrap(), expected);
    }
}
