use crate::{Refused, SMALL, document, plain_fault, text};

/// What chips takes from the header of a requirement.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Requirement {
    /// The id, such as `RQ-one-door`.
    pub id: String,
    /// The title.
    pub title: String,
}

impl Requirement {
    /// Reads a requirement. It stops at the first line that is wrong.
    ///
    /// # Errors
    ///
    /// The document does not have the form of a requirement.
    pub fn read(bytes: &[u8]) -> Result<Requirement, Refused> {
        document(bytes, SMALL)?;
        let Some((b"---", mut rest)) = next_line(bytes) else {
            return Err(Refused::at(1, "the first line is not '---'"));
        };
        let (mut id, mut title) = (None, None);
        for number in 2.. {
            let Some((line, after)) = next_line(rest) else {
                return Err(Refused::all("the header has no last line '---'"));
            };
            rest = after;
            if line == b"---" {
                break;
            }
            match header_line(line) {
                Some(HeaderLine::Id(value)) if id.is_none() => id = Some(text(value)?),
                Some(HeaderLine::Title(value)) if title.is_none() => title = Some(text(value)?),
                Some(HeaderLine::Id(_)) => return Err(Refused::at(number, "this is a second id")),
                Some(HeaderLine::Title(_)) => {
                    return Err(Refused::at(number, "this is a second title"));
                }
                None => return Err(Refused::at(number, header_fault(line))),
            }
        }
        let id = id.ok_or_else(|| Refused::all("the header has no id"))?;
        let title = title.ok_or_else(|| Refused::all("the header has no title"))?;
        if rest.iter().all(|byte| b" \t\r\n".contains(byte)) {
            return Err(Refused::all("there is no text after the header"));
        }
        Ok(Requirement { id, title })
    }
}

/// The reason for a line that [`header_line`] refused.
fn header_fault(line: &[u8]) -> String {
    if line.starts_with(b"id: ") {
        "the id is not 'RQ-' and words of a-z and 0-9 with one '-' between them".into()
    } else if let Some(fault) = line.strip_prefix(b"title: ").and_then(plain_fault) {
        format!("the title is wrong: {fault}")
    } else {
        "this is not 'id: <id>', 'title: <title>' or '---'".into()
    }
}

/// The first line of `text` without its line end, and the text after that line end.
///
/// A line ends with `\n` or with `\r\n`, and the last line can have no line end. A `\r` in another
/// place is a part of the line. It returns `None` only for an empty text.
pub fn next_line(text: &[u8]) -> Option<(&[u8], &[u8])> {
    if text.is_empty() {
        return None;
    }
    let mut i = 0;
    while i < text.len() {
        if text[i] == b'\n' {
            let end = if i > 0 && text[i - 1] == b'\r' {
                i - 1
            } else {
                i
            };
            return Some((&text[..end], &text[i + 1..]));
        }
        i += 1;
    }
    Some((text, &text[text.len()..]))
}

/// What a line of the header says.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum HeaderLine<'a> {
    /// The id, without `id: `.
    Id(&'a [u8]),
    /// The title, without `title: `.
    Title(&'a [u8]),
}

/// Reads one line of the header, without its line end. It returns `None` when the line is not
/// `id: ` with a good id, or `title: ` with a good title.
pub fn header_line(line: &[u8]) -> Option<HeaderLine<'_>> {
    if let Some(id) = after(line, b"id: ") {
        return if is_requirement_id(id) {
            Some(HeaderLine::Id(id))
        } else {
            None
        };
    }
    let title = after(line, b"title: ")?;
    if plain_fault(title).is_none() {
        Some(HeaderLine::Title(title))
    } else {
        None
    }
}

/// The text after `start`, or nothing when the text does not start with it.
pub(crate) fn after<'a>(text: &'a [u8], start: &[u8]) -> Option<&'a [u8]> {
    if text.len() < start.len() {
        return None;
    }
    let mut i = 0;
    while i < start.len() {
        if text[i] != start[i] {
            return None;
        }
        i += 1;
    }
    Some(&text[start.len()..])
}

/// Whether this is `RQ-` and one or more words of `a` to `z` and `0` to `9`, with one `-` between them.
pub(crate) fn is_requirement_id(id: &[u8]) -> bool {
    let Some(words) = after(id, b"RQ-") else {
        return false;
    };
    let mut after_hyphen = true;
    let mut i = 0;
    while i < words.len() {
        match words[i] {
            b'-' if after_hyphen => return false,
            b'-' => after_hyphen = true,
            b'a'..=b'z' | b'0'..=b'9' => after_hyphen = false,
            _ => return false,
        }
        i += 1;
    }
    !after_hyphen
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn an_id_has_one_form() {
        for id in ["RQ-a", "RQ-one-door", "RQ-0"] {
            assert!(is_requirement_id(id.as_bytes()), "{id}");
        }
        for id in [
            "", "RQ", "RQ-", "RQ--a", "RQ-a-", "RQ-a--b", "RQ-A", "rq-a", "DD-a", "RQ-é",
        ] {
            assert!(!is_requirement_id(id.as_bytes()), "{id}");
        }
    }

    #[test]
    fn a_requirement_can_have_the_line_ends_of_windows() {
        let found = Requirement::read(b"---\r\ntitle: T\r\nid: RQ-a\r\n---\r\nx").unwrap();
        assert_eq!((found.id.as_str(), found.title.as_str()), ("RQ-a", "T"));
    }

    #[test]
    fn a_refusal_names_the_first_wrong_line() {
        for (text, line) in [
            ("", Some(1)),
            ("---\r", Some(1)),
            ("---\nid: RQ-a\nid: RQ-b\n---\nx", Some(3)),
            ("---\nid: RQ-a\ntitle: T\n--- \nx", Some(4)),
            ("---\nid: RQ-a\ntitle: T\n", None),
            ("---\nid: RQ-a\n---\nx", None),
            ("---\nid: RQ-a\ntitle: T\n---\n \t\r\n", None),
        ] {
            assert_eq!(
                Requirement::read(text.as_bytes()).unwrap_err().line,
                line,
                "{text:?}"
            );
        }
    }
}
