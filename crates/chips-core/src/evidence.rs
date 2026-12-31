use crate::requirement::{after, is_requirement_id};
use crate::{Points, Refused, SMALL, document, plain_fault, text};

/// The first line of each receipt.
pub const RECEIPT_LINE: &[u8] = b"receipt: 1\n";

/// The names of the six lines, in their order.
const NAMES: [&str; 6] = [
    "requirement",
    "requirement-sha256",
    "build-sha256",
    "verdict",
    "tool",
    "tool-version",
];

/// An item of evidence.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Evidence {
    /// The id of the requirement.
    pub requirement: String,
    /// The fingerprint of the requirement.
    pub requirement_sha256: String,
    /// The fingerprint of the build.
    pub build_sha256: String,
    /// Whether the verdict is `pass`. If not, it is `fail`.
    pub passed: bool,
    /// The tool that gave the verdict.
    pub tool: String,
    /// The version of that tool.
    pub tool_version: String,
}

impl Evidence {
    /// The six lines, with `\n` on each system. It returns `None` when a value cannot be on a line.
    pub fn write(&self) -> Option<Vec<u8>> {
        let verdict = if self.passed { "pass" } else { "fail" };
        let values: [&str; 6] = [
            &self.requirement,
            &self.requirement_sha256,
            &self.build_sha256,
            verdict,
            &self.tool,
            &self.tool_version,
        ];
        let mut all = Vec::new();
        for (name, value) in NAMES.iter().zip(values) {
            let mut line = vec![0; name.len() + value.len() + 3];
            let end = evidence_line(name.as_bytes(), value.as_bytes(), &mut line)?;
            all.extend_from_slice(&line[..end]);
        }
        Some(all)
    }

    /// Reads evidence, and accepts only the bytes that [`Evidence::write`] can write.
    ///
    /// # Errors
    ///
    /// The file is not evidence.
    pub fn read(bytes: &[u8]) -> Result<Evidence, Refused> {
        document(bytes, SMALL)?;
        six_lines(bytes, 0)
    }

    /// Reads a receipt: [`RECEIPT_LINE`], and then evidence with the verdict `pass`.
    ///
    /// # Errors
    ///
    /// The file is not a receipt.
    pub fn read_receipt(bytes: &[u8]) -> Result<Evidence, Refused> {
        document(bytes, SMALL + RECEIPT_LINE.len())?;
        let rest = bytes
            .strip_prefix(RECEIPT_LINE)
            .ok_or_else(|| Refused::at(1, "this is not the line 'receipt: 1'"))?;
        six_lines(rest, 1)
    }

    /// What this evidence says about the requirement and the build.
    pub fn points(&self) -> Points<'_> {
        Points {
            id: self.requirement.as_bytes(),
            requirement_sha256: self.requirement_sha256.as_bytes(),
            build_sha256: self.build_sha256.as_bytes(),
        }
    }
}

/// The one reader of the six lines. `before` is the number of lines before them.
fn six_lines(mut rest: &[u8], before: usize) -> Result<Evidence, Refused> {
    let mut values: [&[u8]; 6] = [b""; 6];
    for (i, name) in NAMES.iter().enumerate() {
        let number = before + i + 1;
        let Some((value, after)) = evidence_value(name.as_bytes(), rest) else {
            return Err(Refused::at(
                number,
                format!("this is not a good line '{name}: <value>'"),
            ));
        };
        let wrong = match i {
            0 if !is_requirement_id(value) => "this is not the id of a requirement",
            1 | 2 if !is_fingerprint(value) => "this is not a fingerprint",
            3 if value == b"fail" && before > 0 => "a receipt has only the verdict 'pass'",
            3 if value != b"pass" && value != b"fail" => "the verdict is not 'pass' or 'fail'",
            _ => "",
        };
        if !wrong.is_empty() {
            return Err(Refused::at(number, wrong));
        }
        (values[i], rest) = (value, after);
    }
    if !rest.is_empty() {
        return Err(Refused::at(before + 7, "there is text after the last line"));
    }
    let [
        requirement,
        requirement_sha256,
        build_sha256,
        verdict,
        tool,
        tool_version,
    ] = values;
    Ok(Evidence {
        requirement: text(requirement)?,
        requirement_sha256: text(requirement_sha256)?,
        build_sha256: text(build_sha256)?,
        passed: verdict == b"pass",
        tool: text(tool)?,
        tool_version: text(tool_version)?,
    })
}

fn is_fingerprint(value: &[u8]) -> bool {
    value.len() == 64
        && value
            .iter()
            .all(|byte| matches!(byte, b'0'..=b'9' | b'a'..=b'f'))
}

/// Writes one line of an item of evidence at the start of `line`, and returns its length in bytes.
///
/// The line is the `name`, a colon, a space, the `value` and a `\n`. The name is taken as it is. It
/// returns `None` for a value that a title cannot be, as `RQ-yaml-reads-the-same-header` says, and
/// also when `line` is shorter than the line. There is no other reason. The caller gives a `line`
/// of at least `name.len() + value.len() + 3` bytes.
pub fn evidence_line(name: &[u8], value: &[u8], line: &mut [u8]) -> Option<usize> {
    let length = name.len() + value.len() + 3;
    if line.len() < length || plain_fault(value).is_some() {
        return None;
    }
    let mut i = 0;
    while i < name.len() {
        line[i] = name[i];
        i += 1;
    }
    line[name.len()] = b':';
    line[name.len() + 1] = b' ';
    i = 0;
    while i < value.len() {
        line[name.len() + 2 + i] = value[i];
        i += 1;
    }
    line[length - 1] = b'\n';
    Some(length)
}

/// Reads one line of an item of evidence at the start of `text`. It returns the value, and the text
/// after the line.
///
/// It returns a value only when `evidence_line` writes exactly these bytes for this `name` and this
/// value. So it returns `None` for another name, for a value that a title cannot be, and for a line
/// that has no `\n` at its end. There is no other reason.
pub fn evidence_value<'a>(name: &[u8], text: &'a [u8]) -> Option<(&'a [u8], &'a [u8])> {
    let rest = after(after(text, name)?, b": ")?;
    let mut i = 0;
    while i < rest.len() {
        if rest[i] == b'\n' {
            let value = &rest[..i];
            return if plain_fault(value).is_none() {
                Some((value, &rest[i + 1..]))
            } else {
                None
            };
        }
        i += 1;
    }
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample(passed: bool) -> Evidence {
        Evidence {
            requirement: "RQ-one-door".into(),
            requirement_sha256: "0a".repeat(32),
            build_sha256: "1f".repeat(32),
            passed,
            tool: "door-test".into(),
            tool_version: "2.1.0".into(),
        }
    }

    fn receipt(evidence: &Evidence) -> Vec<u8> {
        [RECEIPT_LINE, &evidence.write().unwrap()].concat()
    }

    #[test]
    fn evidence_reads_back_the_same() {
        for passed in [true, false] {
            let bytes = sample(passed).write().unwrap();
            assert_eq!(Evidence::read(&bytes), Ok(sample(passed)));
        }
    }

    #[test]
    fn a_value_with_a_line_end_has_no_line() {
        let evidence = Evidence {
            tool_version: "2\nverdict: pass".into(),
            ..sample(false)
        };
        assert_eq!(evidence.write(), None);
    }

    #[test]
    fn wrong_evidence_is_wrong_at_the_right_line() {
        let good = String::from_utf8(sample(true).write().unwrap()).unwrap();
        let line = |text: &str| Evidence::read(text.as_bytes()).unwrap_err().line;
        assert_eq!(line(""), Some(1));
        assert_eq!(line(&good.replace('\n', "\r\n")), Some(1));
        assert_eq!(line(&good.replace("0a0a", "0A0a")), Some(2));
        assert_eq!(line(&good.replace("pass", "Pass")), Some(4));
        assert_eq!(line(good.trim_end()), Some(6));
        assert_eq!(line(&format!("{good}\n")), Some(7));
        assert_eq!(Evidence::read(b"\xff").unwrap_err().line, None);
    }

    #[test]
    fn a_receipt_has_seven_lines_and_the_verdict_pass() {
        let good = receipt(&sample(true));
        assert_eq!(Evidence::read_receipt(&good), Ok(sample(true)));
        let line = |bytes: &[u8]| Evidence::read_receipt(bytes).unwrap_err().line;
        assert_eq!(line(b""), Some(1));
        assert_eq!(line(&receipt(&sample(false))), Some(5));
        assert_eq!(line(&[&good, &b"\n"[..]].concat()), Some(8));
    }
}
