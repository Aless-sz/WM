//! Offline Spanish suggestions. App builds may embed a verified dictionary at build time.
use std::{
    panic::{catch_unwind, AssertUnwindSafe},
    slice, str,
    sync::OnceLock,
};

use wm_engine::{
    fuzzy::{self, RankScale, Tier, WalkSource, Workspace, NO_HABITS},
    wmdict::{self, Dict, PackedTrie},
    proximity::KeyProximity,
    word_key,
};

const MAX_BYTES: usize = 128;
const MAX_LETTERS: usize = 32;
const MAX_LIMIT: usize = 3;
const INVALID: i32 = -1;
const NO_SPACE: i32 = -2;
const PANIC: i32 = -3;
const NO_CORPUS: i32 = -4;

// Hand-selected test words and arbitrary scores. Not a production dictionary.
fn demo() -> &'static Dict {
    static WORDS: OnceLock<Dict> = OnceLock::new();
    WORDS.get_or_init(|| {
        let trie = PackedTrie::of(&[
            ("hola", 80), ("hogar", 60), ("horario", 50), ("horizonte", 35),
            ("mañana", 85), ("mañanero", 20), ("martes", 40),
            ("café", 100), ("cafetería", 44),
            ("mundo", 90), ("árbol", 50),
        ]);
        Dict::open(wmdict::write(&trie)).expect("valid built-in fixture")
    })
}

fn input_key(input: &str) -> Option<String> {
    if input.len() > MAX_BYTES {
        return None;
    }
    let key = word_key::of_str(input);
    let mut count = 0;
    if key.chars().all(|ch| {
        count += 1;
        matches!(ch, 'a'..='z' | 'á' | 'é' | 'í' | 'ó' | 'ú' | 'ü' | 'ñ') && count <= MAX_LETTERS
    }) && count > 0 {
        Some(key)
    } else {
        None
    }
}

fn query_with<B: AsRef<[u8]>>(
    mode: u32, input: &str, limit: usize, select: impl FnOnce() -> Option<&'static Dict<B>>,
) -> Result<String, i32> where B: 'static {
    if !(1..=MAX_LIMIT).contains(&limit) || mode > 2 {
        return Err(INVALID);
    }
    if input.is_empty() {
        return Ok(String::new());
    }
    let key = input_key(input).ok_or(INVALID)?;
    if mode == 0 {
        return Ok(key);
    }
    let words = select().ok_or(NO_CORPUS)?;
    if mode == 1 {
        return Ok(words.complete(&key, limit).into_iter()
            .map(|hit| hit.word).collect::<Vec<_>>().join("\n"));
    }
    // A known spelling always wins. Refuse auto-insertion: only a user of
    // the bridge can choose to apply any of these candidate spellings.
    if key.chars().count() < 3 || words.contains(&key) {
        return Ok(String::new());
    }
    let source = WalkSource {
        walker: words, log_weight: 0.0, tier: Tier::Dictionary, scale: RankScale::RAW,
    };
    let proximity = KeyProximity::of_rows(&["qwertyuiop", "asdfghjklñ", "zxcvbnm"]);
    let hits = fuzzy::search(&[source], &key, &proximity, 8, &mut Workspace::new(), Some(1), &NO_HABITS);
    Ok(hits.into_iter()
        .filter(|hit| hit.completed_chars == 0 && (hit.edits == 1 || hit.accents > 0))
        .take(limit).map(|hit| hit.word).collect::<Vec<_>>().join("\n"))
}

fn query(mode: u32, input: &str, limit: usize) -> Result<String, i32> {
    query_with(mode, input, limit, || Some(demo()))
}

fn corpus() -> Option<&'static Dict<&'static [u8]>> {
    #[cfg(wm_ios_es_dict)]
    {
        static WORDS: OnceLock<Option<Dict<&'static [u8]>>> = OnceLock::new();
        WORDS.get_or_init(|| {
            Dict::open(&include_bytes!(concat!(env!("OUT_DIR"), "/es_aosp.wmdict"))[..])
        }).as_ref()
    }
    #[cfg(not(wm_ios_es_dict))]
    { None }
}

#[no_mangle]
pub extern "C" fn wm_ios_es_has_dictionary() -> i32 {
    i32::from(cfg!(wm_ios_es_dict))
}

/// Query the fixture engine over an explicit UTF-8 byte buffer. See the C header.
///
/// # Safety
/// Nonempty regions must be valid for the specified lengths for the duration
/// of the call, non-overlapping, and output must be writable. No pointers
/// are retained. A null output with zero capacity is a size query.
#[no_mangle]
pub unsafe extern "C" fn wm_ios_demo_query(
    mode: u32, input: *const u8, input_len: usize, limit: usize,
    output: *mut u8, capacity: usize,
) -> i32 {
    unsafe { ffi_query(query, mode, input, input_len, limit, output, capacity) }
}

/// Use the original Spanish dictionary if this build embeds it.
///
/// # Safety
/// Same pointer and buffer contract as wm_ios_demo_query.
#[no_mangle]
pub unsafe extern "C" fn wm_ios_es_query(
    mode: u32, input: *const u8, input_len: usize, limit: usize,
    output: *mut u8, capacity: usize,
) -> i32 {
    unsafe { ffi_query(
        |mode, input, limit| query_with(mode, input, limit, corpus),
        mode, input, input_len, limit, output, capacity,
    ) }
}

unsafe fn ffi_query(
    resolve: fn(u32, &str, usize) -> Result<String, i32>,
    mode: u32, input: *const u8, input_len: usize, limit: usize,
    output: *mut u8, capacity: usize,
) -> i32 {
    if input_len > MAX_BYTES || (input.is_null() && input_len != 0)
        || (output.is_null() && capacity != 0) || capacity > isize::MAX as usize {
        return INVALID;
    }
    catch_unwind(AssertUnwindSafe(|| {
        let bytes = if input_len == 0 { &[] } else { unsafe { slice::from_raw_parts(input, input_len) } };
        let Ok(input) = str::from_utf8(bytes) else { return INVALID };
        let content = match resolve(mode, input, limit) {
            Ok(s) => s,
            Err(code) => return code,
        };
        let count = content.len() as i32;
        if capacity == 0 && output.is_null() {
            return count;
        }
        if content.len() > capacity {
            return NO_SPACE;
        }
        if count != 0 {
            unsafe { std::ptr::copy_nonoverlapping(content.as_ptr(), output, content.len()) };
        }
        count
    })).unwrap_or(PANIC)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normalization_reuses_wm_engine() {
        assert_eq!(query(0, "MAN\u{0303}ANA", 1).unwrap(), "mañana");
        assert_eq!(query(0, "CAFE\u{0301}", 1).unwrap(), "café");
    }

    #[test]
    fn exact_prefix_is_ordered_and_limited() {
        assert_eq!(query(1, "HO", 3).unwrap(), "hola\nhogar\nhorario");
        assert_eq!(query(1, "man\u{0303}", 1).unwrap(), "mañana");
        assert_eq!(query(1, "zzz", 3).unwrap(), "");
    }

    #[test]
    fn correction_only_offers_alternatives() {
        assert!(query(2, "mndo", 3).unwrap().lines().any(|s| s == "mundo"));
        assert_eq!(query(2, "mundo", 3).unwrap(), "");
        assert_eq!(query(2, "mu", 3).unwrap(), "");
        assert_eq!(query(2, "xyz", 3).unwrap(), "");
    }

    #[cfg(wm_ios_es_dict)]
    #[test]
    fn packaged_original_corpus_is_used() {
        let words = corpus().expect("valid original word list");
        assert_eq!(words.word_count(), 50_000);
        assert_eq!(words.frequency_of("café"), 127);
        let candidates = query_with(1, "graci", 3, corpus).unwrap();
        assert!(candidates.lines().any(|word| word == "gracias"));
        assert_eq!(query_with(2, "café", 3, corpus).unwrap(), "");
    }

    #[test]
    fn rejects_non_tokens_and_bad_limits() {
        for value in ["@hola", "hola mundo", "12", "🙂", "a\n", &"a".repeat(33)] {
            assert_eq!(query(1, value, 1), Err(INVALID));
        }
        assert_eq!(query(3, "ho", 1), Err(INVALID));
        assert_eq!(query(1, "ho", 4), Err(INVALID));
        assert_eq!(query(1, "", 1), Ok(String::new()));
    }
}
