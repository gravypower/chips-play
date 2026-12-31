use crate::signature::read_key;
use crate::{Refused, SMALL, document, next_line, text};
use std::collections::BTreeMap;

/// The people that the reader trusts: a name for each key.
#[derive(Clone, Debug)]
pub struct Signers(BTreeMap<[u8; 32], String>);

impl Signers {
    /// Reads the list. One wrong line, or one key two times, is wrong for the full list.
    ///
    /// # Errors
    ///
    /// The list does not have the form of a list of signers.
    pub fn read(file: &[u8]) -> Result<Signers, Refused> {
        document(file, SMALL)?;
        let mut signers = BTreeMap::new();
        let (mut rest, mut number) = (file, 0);
        while let Some((line, after)) = next_line(rest) {
            (rest, number) = (after, number + 1);
            let mut words = line
                .split(|byte| matches!(byte, b' ' | b'\t'))
                .filter(|word| !word.is_empty());
            let Some(name) = words.next().filter(|word| !word.starts_with(b"#")) else {
                continue;
            };
            if !name
                .iter()
                .all(|byte| byte.is_ascii_alphanumeric() || b"._-+@".contains(byte))
            {
                return Err(Refused::at(
                    number,
                    "the name has a character that a name cannot have",
                ));
            }
            if words.next() != Some(b"ssh-ed25519") {
                return Err(Refused::at(
                    number,
                    "the word after the name is not ssh-ed25519",
                ));
            }
            let key = read_key(words.next().unwrap_or_default())
                .map_err(|e| Refused::at(number, e.reason))?;
            if signers.insert(key, text(name)?).is_some() {
                return Err(Refused::at(number, "this key is there two times"));
            }
        }
        Ok(Signers(signers))
    }

    pub(crate) fn name_of(&self, key: &[u8; 32]) -> Option<&str> {
        self.0.get(key).map(String::as_str)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    const KEY: &str =
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA";

    #[test]
    fn a_line_can_have_a_comment_and_more_spaces() {
        let list = format!("# nobody\r\n\n \tana\t {KEY}  my laptop # 2 \r\n");
        assert_eq!(
            Signers::read(list.as_bytes()).unwrap().name_of(&[0; 32]),
            Some("ana")
        );
        assert_eq!(Signers::read(b"").unwrap().name_of(&[0; 32]), None);
    }

    #[test]
    fn one_wrong_line_is_wrong_for_the_full_list() {
        for line in [
            format!("ana {KEY}"),
            format!("a*b {KEY}"),
            "ben".into(),
            "ben ssh-rsa AAAA".into(),
        ] {
            let list = format!("ana {KEY}\n{line}\n");
            assert_eq!(
                Signers::read(list.as_bytes()).unwrap_err().line,
                Some(2),
                "{line}"
            );
        }
    }
}
