/// Why a text cannot be a title, a tool or a version, or nothing when it can.
///
/// These limits make sure that a YAML reader finds the same text, and that the text stays on its own
/// line. `RQ-yaml-reads-the-same-header` has the list. The caller checks the UTF-8.
pub fn plain_fault(text: &[u8]) -> Option<&'static str> {
    if text.is_empty() {
        return Some("it is empty");
    }
    let last = text[text.len() - 1];
    if text[0] == b' ' || last == b' ' {
        return Some("it starts or ends with a space");
    }
    if last == b':' {
        return Some("it ends with ':'");
    }
    #[rustfmt::skip]
    let has_a_meaning = matches!(
        text[0],
        b'-' | b'?' | b':' | b',' | b'[' | b']' | b'{' | b'}' | b'#' | b'&' | b'*' | b'!' | b'|'
            | b'>' | b'\'' | b'"' | b'%' | b'@' | b'`'
    );
    if has_a_meaning {
        return Some("it starts with a character that has a meaning in YAML");
    }
    let mut i = 0;
    while i < text.len() {
        if is_control(text, i) {
            return Some("it has a control character or a line end in it");
        }
        if i > 0 && text[i - 1] == b':' && text[i] == b' ' {
            return Some("it has a ':' with a space after it");
        }
        if i > 0 && text[i - 1] == b' ' && text[i] == b'#' {
            return Some("it has a '#' with a space before it");
        }
        i += 1;
    }
    None
}

/// Whether a control character, U+2028, U+2029, U+FEFF, U+FFFE or U+FFFF starts at `i`. In UTF-8,
/// each of them has only one form.
fn is_control(text: &[u8], i: usize) -> bool {
    let first = text[i];
    if first < b' ' || first == 0x7f {
        return true;
    }
    if i + 1 >= text.len() {
        return false;
    }
    let second = text[i + 1];
    if first == 0xc2 {
        return second < 0xa0;
    }
    if i + 2 >= text.len() {
        return false;
    }
    matches!(
        (first, second, text[i + 2]),
        (0xe2, 0x80, 0xa8 | 0xa9) | (0xef, 0xbb, 0xbf) | (0xef, 0xbf, 0xbe | 0xbf)
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn harmless_marks_are_good() {
        for text in [
            "a", "a:b", "a#b", "it's 'x'", "é", "\u{a0}", "\u{fffd}", "😀",
        ] {
            assert_eq!(plain_fault(text.as_bytes()), None, "{text:?}");
        }
    }

    #[test]
    fn a_text_that_yaml_reads_in_another_way_is_wrong() {
        let ends = ["", " a", "a ", "a:", "- a", "`a"];
        let inside = ["a: b", "a #b", "a\tb", "a\nb", "a\rb", "a\u{7f}"];
        let wide = [
            "\u{80}",
            "\u{9f}",
            "a\u{2028}",
            "a\u{2029}",
            "\u{feff}a",
            "\u{fffe}",
            "\u{ffff}",
        ];
        for text in ends.iter().chain(&inside).chain(&wide) {
            assert!(plain_fault(text.as_bytes()).is_some(), "{text:?}");
        }
    }
}
