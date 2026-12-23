//// Unicode normalization on both targets.

/// Normalize the given string to Unicode Normalization Form C (NFC).
///
/// On Erlang this delegates to `unicode:characters_to_nfc_binary/1`;
/// on JavaScript it delegates to `String.prototype.normalize("NFC")`.
/// Both runtimes ship NFC tables, so callers do not need an extra
/// dependency.
///
/// The string comparisons and the word, character, syllable and sentence
/// counts call this first, so that canonically equivalent strings
/// (`"\u{00C1}"` and `"A\u{0301}"`) give the same result.
@external(erlang, "textmetrics_ffi", "to_nfc")
@external(javascript, "../../textmetrics_ffi.mjs", "to_nfc")
pub fn to_nfc(s: String) -> String
