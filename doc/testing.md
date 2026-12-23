# Testing

`just ci` runs formatting, lint, type checking, and the Gleam builds and tests on both targets. CI checks the Gleam floor (1.14.0, OTP 27, Node 22) on Ubuntu and the latest Gleam 1.x on Linux, macOS, and Windows. Generator checks and mutation tests run separately; the nightly workflow repeats the Gleam suite.

## Examples and unit tests

Tests under `test/textmetrics/` cover each algorithm family through the public `textmetrics` module. `test/reference/` pins published values and NFC/NFD equivalence, `test/readme_test.gleam` retains runnable usage examples, and each fixed bug keeps its reproduction in a `test/regression_*_test.gleam` file. Boundary tests cover empty inputs, single graphemes, emoji sequences, and diff behavior.

## Public API

`test/public_api.txt` lists every public type, constructor, constant and function signature, written by `scripts/public_api.py` from `gleam export package-interface`. CI and `just public-api-check` fail when the API no longer matches the file, so a removed function, a changed signature or a new constructor shows up in review. After an intended change, run `just public-api-update` and commit the file.

## Generated properties

`test/property/` and `test/dig_round2_property_test.gleam` use metamon to check the axioms each measure promises: identity, symmetry, non-negativity and the triangle inequality for the distances, the `[0, 1]` range and identity for the similarities, and that a diff's edit script replays to both inputs.

## Metamorphic relations

`test/dig_round3_metamorphic_test.gleam` checks relations between runs: reversing both inputs keeps the Levenshtein distance, a common prefix leaves it unchanged and grows the LCS by its length, Myers' edit cost equals `|old| + |new| - 2 * lcs`, and Patience never costs less than Myers.

## Differential testing

`test/reference/naive_oracle_test.gleam` compares distance implementations with recursive definitions of Levenshtein, optimal string alignment, and LCS length on short strings with repeated letters, accents, and emoji. Damerau-Levenshtein is checked against distance bounds, and `longest_common_subsequence` must return a common subsequence of maximal length. The legacy reference keeps its independent v0.9.0 algorithms, including Jaro's rounded-down transposition count, which the regression tests also check against rapidfuzz and jellyfish values.

## Unified diff round trip

`test/property/unified_round_trip_test.gleam` applies `to_unified` output with an independent test parser. It validates both old and new hunk positions, zero-count ranges, body counts, ordered nonoverlapping hunks, and context/deletions against the old input. Invalid fixtures exercise the parser itself, including a wrong new position in a later hunk. Applying the patch must reconstruct the new input for Myers and patience scripts and zero to four context lines. Context must remain minimal.

## Unicode generation and API boundaries

The Unicode regressions cover unassigned code points, noncharacters, First/Last range interiors, and letters assigned after Unicode 15.1. Word boundary tests cover the UAX #29 rules for apostrophes, periods, and commas inside words and numbers and for format characters; sentence tests cover quotation marks and brackets after a terminator. They also check the effects on sentence counts, polysyllabic words, and SMOG's sentence minimum. The direct nonempty word-syllable fallback is tested separately from phrase counting.

`scripts/test_gen_unicode_category.py` tests the fixed-data generator, malformed ranges, and output preservation and temporary-file cleanup on failure. The regeneration commands are in CONTRIBUTING.md. After the Unicode 17.0 update, every generated function was compared with the fixed Unicode data over all code points on both targets; there were no differences.

`test/unicode_category_table_test.gleam` keeps that comparison in the suite at the edges of every range. `scripts/gen_unicode_category_fixture.py` reads the same hash-checked UCD files with its own parser and writes `test/unicode_category_ranges.gleam`, the plain sorted code point ranges where each function of the generated table is True. For every range the test checks that the first, middle, and last code points are in it, and that the code points just outside it and in the middle of the gap before the next range are not. A shifted bound in the table fails the test.

The API validation tests cover Jaro-Winkler and unified diff error priority before empty or unchanged input shortcuts. Raw readability fixtures include values outside display ranges; separate assertions apply the caller's clamp. Generic list tests use integers and records as well as strings.

## Nightly runs

`.github/workflows/nightly-property.yml` runs the whole suite ten times with `METAMON_RUNS_MULTIPLIER=10`, each pass with a new seed. A failure report prints its seed, so the case can be replayed with `Config(..default_config(), seed: Some(seed))` and kept as a regression test.

## Coverage

`gleam run -m metamon/mutation -- coverage` (`just coverage`) runs the tests on the Erlang target with every module under `src/` measured and writes `build/coverage/lcov.info`. It needs Gleam 1.19 or later, newer than the floor the package supports, because older compilers do not keep the Gleam line numbers that `cover` reports. Run `gleam build --target erlang` first (`just coverage` does), since `gleam run -m` of a dependency module does not compile the package. `.github/workflows/coverage.yml` reports it with octocov on pull requests and main. The first run (2026-11-28) reached 51.9% of the lines (954 of 1839): 96.1% of `src/textmetrics.gleam` (810 of 843) and 14.5% of the generated table `src/textmetrics/internal/unicode_category.gleam` (144 of 996), whose ranges are only reached by text in those categories. After `test/unicode_category_table_test.gleam` was added, the generated table is at 100% (996 of 996). The run of 2026-12-23 reached 99.3% in total (1646 of 1658) and 98.2% of `src/textmetrics.gleam` (650 of 662). Property tests draw new inputs on each run, so this can move by a line or so. Most of the lines left in `src/textmetrics.gleam` are fallback branches for empty lists and failed lookups that the callers never reach.

## Mutation testing

`gleam run -m metamon/mutation` changes one operator, `!` or boolean literal in a module under `src/` at a time and runs `gleam test --target erlang` on each change. `src/textmetrics/internal/unicode_category.gleam` is left out (`--exclude` in `.github/workflows/mutation.yml` and the justfile): it is generated from the Unicode data by `scripts/gen_unicode_category.py`, its 3,162 mutants are range bounds of that table, and they would make a full run take hours. `.github/workflows/mutation.yml` mutates the modules a pull request changes and fails on a survivor that `doc/mutation/baseline.json` does not list; the weekly run mutates every module. `just mutation` runs everything and `just mutation-record` writes the baseline.

The first run (2026-11-27) scored 83.8%. Tests were then added for paragraphs of two and three lines, the silent `e` of `make`, `style` and `goodbye`, an initial `y` (`Ypres`), the digit `9` in a number and the keycaps `0` and `9`, month and day abbreviations, a digit after `e.g.`, Unicode spaces before a capital, closing marks at the end of the text, a period after dotted digits, a repeated bigram in Sorensen-Dice, and Gunning Fog and SMOG on two sentences with polysyllables, and the score rose to 88.4%. After the internal cleanup of 2026-12-23 the modules have 320 mutants instead of 395, because many guards that no input could reach are gone. The baseline is one full local run with two workers on Gleam 1.19.2 and OTP 29, with the five mutants that loop forever changed to lived by hand. Another run without the metamon property tests showed which mutants only random inputs killed, and fixed examples now kill them too. The other 24 survivors change nothing that a caller can see.

- Five are the empty case of a grapheme or of the rest of the text. A grapheme always has a code point, and at the end of the text the last sentence is counted either way.
- Four are code point bounds or flags that no input reaches. U+0080 is neither a letter nor a digit, U+2000 becomes U+2002 under NFC before the whitespace check, and the start-of-word flag of the accented vowel check only matters for the ASCII `y`.
- Three are the length of an abbreviation token. It is only compared with 5, the longest abbreviation, and a token that contains a period never matches an abbreviation. One run reported the length in `push_period` as killed although no result differs, so it stays recorded as lived.
- Two swap inputs of the same length, which the distances do not depend on.
- Three are the checkpoint spacing of the LCS and the Myers search. It changes only how much is kept in memory.
- Two compare a diagonal with the diagonal it was reached from. They always differ by one.
- Three are in patience. A line count never returns to 1 once it has passed it, and the line indices that two comparisons read are distinct.
- Five loop forever, one in `block_size`, one in `next_frontier_loop` and three in `first_pile_above`. Only a timeout or the memory limit of the run stops them. On a machine where earlyoom stops the BEAM with SIGTERM, the BEAM exits with status 0 and the mutant looks alive, so the gate does not count on them.
- Two are in search and similarity. A `top_n` of exactly 0 takes nothing either way, and the floating-point formula does not produce a Jaro score of exactly 0.7.

<!-- mutation:start -->
| Module | Killed | Lived | Timed out | Score |
|---|---:|---:|---:|---:|
| `textmetrics` | 291 | 29 | 0 | 90.9% |
| all | 291 | 29 | 0 | 90.9% |
<!-- mutation:end -->
