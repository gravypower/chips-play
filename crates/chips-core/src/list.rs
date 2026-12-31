/// Writes one line of the list at the start of `line`, and returns its length in bytes.
///
/// It returns `None` for a name that is empty or has a `\n`, a `\r` or a `\` in it. The caller
/// gives a `line` with at least `fingerprint.len() + name.len() + 3` bytes.
///
/// # Panics
///
/// When `line` is shorter than that.
pub fn list_line(fingerprint: &[u8], name: &[u8], line: &mut [u8]) -> Option<usize> {
    if name.is_empty() {
        return None;
    }
    let mut end = 0;
    let mut i = 0;
    while i < fingerprint.len() {
        line[end] = fingerprint[i];
        end += 1;
        i += 1;
    }
    line[end] = b' ';
    line[end + 1] = b' ';
    end += 2;
    i = 0;
    while i < name.len() {
        if matches!(name[i], b'\n' | b'\r' | b'\\') {
            return None;
        }
        line[end] = name[i];
        end += 1;
        i += 1;
    }
    line[end] = b'\n';
    Some(end + 1)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_line_has_the_form_of_sha256sum() {
        let mut line = [0; 20];
        let end = list_line(b"00ff", b"a b.txt", &mut line).unwrap();
        assert_eq!(&line[..end], b"00ff  a b.txt\n");
    }

    #[test]
    fn an_unclear_name_has_no_line() {
        for name in ["", "a\nb", "a\r", "\\"] {
            assert_eq!(
                list_line(b"00", name.as_bytes(), &mut [0; 20]),
                None,
                "{name:?}"
            );
        }
    }
}
