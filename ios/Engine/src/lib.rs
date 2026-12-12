//! Offline suggestions. Verified language corpora can be embedded at build time.
mod locale;
use locale::Language;
use std::{
    borrow::{Borrow, Cow},
    panic::{catch_unwind, AssertUnwindSafe},
    slice, str,
    sync::OnceLock,
};

use wm_engine::{
    fuzzy::{self, RankScale, Tier, WalkSource, Workspace, NO_HABITS},
    glide::{keymap::KeyMap, Decoder, Point, Source, Tuning},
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

fn input_key(input: &str) -> Option<Cow<'_, str>> {
    input_key_for(Language::Spanish, input)
}

fn input_key_for(language: Language, input: &str) -> Option<Cow<'_, str>> {
    // Every locale admits a-z. Such tokens are already lower-case and NFC;
    // borrow only for this call, without invoking Unicode normalization.
    if (1..=MAX_LETTERS).contains(&input.len()) && input.bytes().all(|b| b.is_ascii_lowercase()) {
        return Some(Cow::Borrowed(input));
    }
    normalized_key(language, input)
}

fn normalized_key(language: Language, input: &str) -> Option<Cow<'_, str>> {
    if input.len() > MAX_BYTES {
        return None;
    }
    let key = word_key::of_str(input);
    let mut count = 0;
    if key.chars().all(|ch| {
        count += 1;
        language.accepts(ch) && count <= MAX_LETTERS
    }) && count > 0 {
        Some(Cow::Owned(key))
    } else {
        None
    }
}

fn query_with<B: AsRef<[u8]>>(
    language: Language, mode: u32, input: &str, limit: usize, select: impl FnOnce() -> Option<&'static Dict<B>>,
) -> Result<String, i32> where B: 'static {
    query_with_proximity(language, mode, input, limit, select, Language::proximity)
}

fn query_with_proximity<B: AsRef<[u8]> + 'static, P: Borrow<KeyProximity>>(
    language: Language, mode: u32, input: &str, limit: usize,
    select: impl FnOnce() -> Option<&'static Dict<B>>,
    proximity_for: impl FnOnce(Language) -> P,
) -> Result<String, i32> {
    query_with_key(language, mode, input, limit, select, proximity_for, input_key_for)
}

fn query_with_key<'a, B: AsRef<[u8]> + 'static, P: Borrow<KeyProximity>>(
    language: Language, mode: u32, input: &'a str, limit: usize,
    select: impl FnOnce() -> Option<&'static Dict<B>>,
    proximity_for: impl FnOnce(Language) -> P,
    key_for: impl FnOnce(Language, &'a str) -> Option<Cow<'a, str>>,
) -> Result<String, i32> {
    if !(1..=MAX_LIMIT).contains(&limit) || mode > 2 {
        return Err(INVALID);
    }
    if input.is_empty() {
        return Ok(String::new());
    }
    let key = key_for(language, input).ok_or(INVALID)?;
    if mode == 0 {
        return Ok(key.into_owned());
    }
    let words = select().ok_or(NO_CORPUS)?;
    // Query keys passed input_key_for (at most MAX_LETTERS Unicode scalars).
    // Reuse one stack-encoded key for completion, lookup and fuzzy traversal.
    let mut typed = [0_u16; MAX_LETTERS * 2];
    let mut count = 0;
    for unit in key.encode_utf16() {
        typed[count] = unit;
        count += 1;
    }
    let typed = &typed[..count];
    if mode == 1 {
        // complete_units is the same walker used by complete(). Serialize
        // directly, without per-word Strings or an intermediate result Vec.
        let mut result = String::new();
        for (index, (word, _)) in words.complete_units(typed, limit).into_iter().enumerate() {
            if index != 0 { result.push('\n'); }
            for scalar in char::decode_utf16(word) {
                result.push(scalar.unwrap_or(char::REPLACEMENT_CHARACTER));
            }
        }
        return Ok(result);
    }
    // A known spelling always wins. Refuse auto-insertion: only a user of
    // the bridge can choose to apply any of these candidate spellings.
    if key.chars().count() < 3 || words.frequency_of_units(typed) > 0 {
        return Ok(String::new());
    }
    let source = WalkSource {
        walker: words, log_weight: 0.0, tier: Tier::Dictionary, scale: RankScale::RAW,
    };
    let proximity = proximity_for(language);
    let hits = fuzzy::search_units(&[source], typed, proximity.borrow(), 8,
        &mut Workspace::new(), 1, None, &NO_HABITS, None);
    let mut result = String::new();
    for hit in hits.into_iter().filter(|hit|
        hit.completed_chars == 0 && (hit.edits == 1 || hit.accents > 0)).take(limit) {
        if !result.is_empty() { result.push('\n'); }
        for scalar in char::decode_utf16(hit.word) {
            result.push(scalar.unwrap_or(char::REPLACEMENT_CHARACTER));
        }
    }
    Ok(result)
}

fn query(mode: u32, input: &str, limit: usize) -> Result<String, i32> {
    query_with(Language::Spanish, mode, input, limit, || Some(demo()))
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

fn corpus_for(language: Language) -> Option<&'static Dict<&'static [u8]>> {
    macro_rules! extra {
        ($flag:ident, $name:literal) => {{
            #[cfg($flag)]
            {
                static WORDS: OnceLock<Option<Dict<&'static [u8]>>> = OnceLock::new();
                WORDS.get_or_init(|| {
                    Dict::open(&include_bytes!(concat!(env!("OUT_DIR"), "/", $name))[..])
                }).as_ref()
            }
            #[cfg(not($flag))]
            { None }
        }};
    }
    match language {
        Language::Spanish => corpus(),
        Language::English => extra!(wm_ios_en_dict, "en_aosp.wmdict"),
        Language::French => extra!(wm_ios_fr_dict, "fr_aosp.wmdict"),
    }
}

#[no_mangle]
pub extern "C" fn wm_ios_has_dictionary(language: u32) -> i32 {
    i32::from(match Language::from_abi(language) {
        Some(Language::Spanish) => cfg!(wm_ios_es_dict),
        Some(Language::English) => cfg!(wm_ios_en_dict),
        Some(Language::French) => cfg!(wm_ios_fr_dict),
        None => false,
    })
}

/// Same buffer and pointer safety contract as wm_ios_demo_query; one selected language only.
#[no_mangle]
pub unsafe extern "C" fn wm_ios_query(
    language: u32, mode: u32, input: *const u8, input_len: usize, limit: usize,
    output: *mut u8, capacity: usize,
) -> i32 {
    let Some(language) = Language::from_abi(language) else { return INVALID };
    unsafe { ffi_query(
        |mode, input, limit| query_with(language, mode, input, limit, || corpus_for(language)),
        mode, input, input_len, limit, output, capacity,
    ) }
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
        |mode, input, limit| query_with(Language::Spanish, mode, input, limit, corpus),
        mode, input, input_len, limit, output, capacity,
    ) }
}

unsafe fn ffi_query(
    resolve: impl FnOnce(u32, &str, usize) -> Result<String, i32>,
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

const GLIDE_MAX_POINTS: usize = 128;
const GLIDE_MAX_KEYS: usize = 40;
const GLIDE_MAX_CENTERS: usize = 27;
const GLIDE_MAX_MS: u32 = 8_000;

#[repr(C)]
#[derive(Clone, Copy)]
pub struct WmIosGlidePoint {
    pub x: f32,
    pub y: f32,
    pub t_ms: u32,
}

#[repr(C)]
#[derive(Clone, Copy)]
pub struct WmIosGlideKey {
    pub x: f32,
    pub y: f32,
    pub code_point: u32,
}

fn glide_geometry(
    points: &[WmIosGlidePoint], keys: &[WmIosGlideKey], key_width: f32,
) -> Result<KeyMap, i32> {
    if !(3..=GLIDE_MAX_POINTS).contains(&points.len())
        || !(3..=GLIDE_MAX_KEYS).contains(&keys.len())
        || !(8.0..=200.0).contains(&key_width)
    {
        return Err(INVALID);
    }
    let is_coord = |n: f32| n.is_finite() && n.abs() <= 64.0 * key_width;
    if points[0].t_ms != 0 || points[points.len() - 1].t_ms > GLIDE_MAX_MS
        || points.iter().any(|p| !is_coord(p.x) || !is_coord(p.y))
        || points.windows(2).any(|p| p[0].t_ms > p[1].t_ms)
    {
        return Err(INVALID);
    }
    // Reject malformed geometry before allocating the decoder's owned map.
    // Preserve first-seen centres and alias tolerance when assigning key IDs.
    let mut centers = [(0.0_f32, 0.0_f32); GLIDE_MAX_CENTERS];
    let mut center_count = 0;
    let mut codes = [(0_i32, 0_i32); GLIDE_MAX_KEYS];
    for (key, slot) in keys.iter().zip(&mut codes) {
        if !matches!(char::from_u32(key.code_point), Some('a'..='z' | 'á' | 'é' | 'í' | 'ó' | 'ú' | 'ü' | 'ñ'))
            || !is_coord(key.x) || !is_coord(key.y)
        {
            return Err(INVALID);
        }
        let (x, y) = (key.x / key_width, key.y / key_width);
        let index = match centers[..center_count].iter().position(|&(old_x, old_y)| {
            (old_x - x).abs() <= 1e-3 && (old_y - y).abs() <= 1e-3
        }) {
            Some(index) => index,
            None => {
                if center_count == GLIDE_MAX_CENTERS { return Err(INVALID); }
                let index = center_count;
                centers[index] = (x, y);
                center_count += 1;
                index
            }
        };
        *slot = (key.code_point as i32, index as i32);
    }
    if center_count < 3 { return Err(INVALID); }
    let codes = &mut codes[..keys.len()];
    codes.sort_unstable_by_key(|(cp, _)| *cp);
    if codes.windows(2).any(|pair| pair[0].0 == pair[1].0) { return Err(INVALID); }
    let (xs, ys): (Vec<f32>, Vec<f32>) = centers[..center_count].iter().copied().unzip();
    let (code_points, key_of): (Vec<i32>, Vec<i32>) = codes.iter().copied().unzip();
    Ok(KeyMap::new(xs, ys, code_points, key_of))
}

fn glide_with<B: AsRef<[u8]>>(
    points: &[WmIosGlidePoint], keys: &[WmIosGlideKey], key_width: f32, limit: usize,
    select: impl FnOnce() -> Option<&'static Dict<B>>,
) -> Result<String, i32> where B: 'static {
    if !(1..=MAX_LIMIT).contains(&limit) { return Err(INVALID); }
    let map = glide_geometry(points, keys, key_width)?;
    let words = select().ok_or(NO_CORPUS)?;
    // The validated stroke is capped at 128 samples. This scratch lives
    // only for this call; the decoder receives exactly the initialized prefix.
    let mut path = [Point { x: 0.0, y: 0.0, t: 0 }; GLIDE_MAX_POINTS];
    for (dst, point) in path.iter_mut().zip(points) {
        *dst = Point { x: point.x, y: point.y, t: i64::from(point.t_ms) };
    }
    let source = Source { walker: words, log_weight: 0.0, tier: Tier::Dictionary,
                          min_frequency: 0, scale: RankScale::RAW };
    let tuning = Tuning { shape_seeding: false, learned_shape_gain: 0.0, ..Tuning::default() };
    let mut decoder = Decoder::new(tuning);
    let candidates = decoder.decode(&path[..points.len()], &map, key_width, &[source], limit, None, 0);
    let words = candidates.into_iter().filter_map(|candidate| {
        let word = String::from_utf16(&candidate.word).ok()?;
        (input_key(&word).as_deref() == Some(word.as_str())).then_some(word)
    }).take(limit);
    let mut result = String::new();
    for word in words {
        if !result.is_empty() { result.push('\n'); }
        result.push_str(&word);
    }
    Ok(result)
}

/// Decode one completed stroke against the bundled Spanish dictionary only.
///
/// # Safety
/// The declared point/key arrays must be readable/aligned, output writable;
/// valid for this call, with output disjoint from the inputs. See C header.
#[no_mangle]
pub unsafe extern "C" fn wm_ios_es_glide(
    points: *const WmIosGlidePoint, point_count: usize,
    keys: *const WmIosGlideKey, key_count: usize, key_width: f32, limit: usize,
    output: *mut u8, capacity: usize,
) -> i32 {
    if !(3..=GLIDE_MAX_POINTS).contains(&point_count) || !(3..=GLIDE_MAX_KEYS).contains(&key_count)
        || points.is_null() || keys.is_null()
        || points as usize % std::mem::align_of::<WmIosGlidePoint>() != 0
        || keys as usize % std::mem::align_of::<WmIosGlideKey>() != 0
        || (output.is_null() && capacity != 0) || capacity > isize::MAX as usize
    {
        return INVALID;
    }
    catch_unwind(AssertUnwindSafe(|| {
        let points = unsafe { slice::from_raw_parts(points, point_count) };
        let keys = unsafe { slice::from_raw_parts(keys, key_count) };
        let content = match glide_with(points, keys, key_width, limit, corpus) {
            Ok(content) => content,
            Err(code) => return code,
        };
        let count = content.len() as i32;
        if output.is_null() && capacity == 0 { return count; }
        if content.len() > capacity { return NO_SPACE; }
        if count != 0 {
            unsafe { std::ptr::copy_nonoverlapping(content.as_ptr(), output, content.len()) };
        }
        count
    })).unwrap_or(PANIC)
}

#[cfg(test)]
mod tests {
    fn glide_grid() -> Vec<WmIosGlideKey> {
        let mut keys = Vec::new();
        for (row, letters) in ["qwertyuiop", "asdfghjklñ", "zxcvbnm"].iter().enumerate() {
            for (col, ch) in letters.chars().enumerate() {
                keys.push(WmIosGlideKey {
                    x: 20.0 + (col as f32 + 0.45 * row as f32) * 40.0,
                    y: 20.0 + row as f32 * 46.0,
                    code_point: u32::from(ch),
                });
            }
        }
        for (base, accent) in [('a','á'), ('e','é'), ('i','í'), ('o','ó'), ('u','ú'), ('u','ü')] {
            let mut key = *keys.iter().find(|k| k.code_point == u32::from(base)).unwrap();
            key.code_point = u32::from(accent);
            keys.push(key);
        }
        keys
    }

    fn glide_stroke(keys: &[WmIosGlideKey], word: &str) -> Vec<WmIosGlidePoint> {
        let letters: Vec<_> = word.chars().map(|ch| {
            *keys.iter().find(|k| k.code_point == u32::from(ch)).unwrap()
        }).collect();
        let mut stroke = Vec::new();
        for pair in letters.windows(2) {
            for i in 0..6 {
                let f = i as f32 / 6.0;
                stroke.push(WmIosGlidePoint {
                    x: pair[0].x + (pair[1].x - pair[0].x) * f,
                    y: pair[0].y + (pair[1].y - pair[0].y) * f,
                    t_ms: 20 * stroke.len() as u32,
                });
            }
        }
        let last = letters.last().unwrap();
        stroke.push(WmIosGlidePoint { x: last.x, y: last.y, t_ms: 20 * stroke.len() as u32 });
        stroke
    }

    #[test]
    fn glide_fixture_reads_word_and_alias_geometry() {
        let keys = glide_grid();
        for word in ["hola", "mañana"] {
            let stroke = glide_stroke(&keys, word);
            let map = glide_geometry(&stroke, &keys, 40.0).unwrap();
            assert_eq!(map.key_count(), 27);
            assert_eq!(map.key_index('a' as i32), map.key_index('á' as i32));
            assert_ne!(map.key_index('n' as i32), map.key_index('ñ' as i32));
            let candidates = glide_with(&stroke, &keys, 40.0, 3, || Some(demo())).unwrap();
            assert!(candidates.lines().any(|candidate| candidate == word), "{word}: {candidates}");
        }
    }

    // Keep the production ABI untimed by default. This opt-in release test
    // reproduces the call stages and checks its output against the normal path.
    #[cfg(target_os = "linux")]
    #[test]
    #[ignore = "manual release profile; no CI timing threshold"]
    fn glide_phase_profile() {
        use std::{hint::black_box, time::Instant};

        fn profile_stats(samples: &mut [u128]) -> String {
            samples.sort_unstable();
            let n = samples.len() - 1;
            format!("{}/{}/{}/{}/{}", samples[0], samples[n / 10], samples[n / 2],
                    samples[(9*n + 9) / 10], samples[n])
        }
        let words = corpus().expect("pack the checksum-verified Spanish corpus");
        let keys = glide_grid();
        assert_eq!(keys.len(), 33);
        let cases = [("hola", false), ("mañana", false), ("año", false),
                     ("café", false), ("pingüino", false), ("mañana", true)];
        let paths: Vec<_> = cases.iter().map(|&(word, uneven)| {
            let stroke = glide_stroke(&keys, word);
            if !uneven { return stroke; }
            let mut varied: Vec<_> = stroke.iter().copied().enumerate()
                .filter(|(i, _)| i % 4 != 2 || *i + 1 == stroke.len())
                .map(|(i, mut point)| {
                    point.x += ((i % 5) as f32 - 2.0) * 1.3;
                    point.y += ((i % 7) as f32 - 3.0) * 0.8;
                    point.t_ms += (i % 5) as u32 * 2;
                    point
                }).collect();
            varied[0].t_ms = 0;
            varied
        }).collect();
        let expected: Vec<_> = paths.iter().map(|stroke| {
            let output = glide_with(stroke, &keys, 40.0, 3, corpus).unwrap();
            assert!(!output.is_empty());
            output
        }).collect();
        let mut phases = [[[0u128; 21]; 4]; 6];
        let mut effort = [[0u64; 4]; 6];
        for repetition in 0..21 {
            for slot in 0..cases.len() {
                let n = (repetition + if repetition % 2 == 0 { slot } else { cases.len() - 1 - slot }) % cases.len();
                let stroke = black_box(&paths[n]);
                let start = Instant::now();
                let map = glide_geometry(stroke, &keys, 40.0).unwrap();
                let mut path = [Point { x: 0.0, y: 0.0, t: 0 }; GLIDE_MAX_POINTS];
                for (dst, point) in path.iter_mut().zip(stroke) {
                    *dst = Point { x: point.x, y: point.y, t: i64::from(point.t_ms) };
                }
                phases[n][0][repetition] = start.elapsed().as_nanos();
                let source = Source { walker: words, log_weight: 0.0, tier: Tier::Dictionary,
                                      min_frequency: 0, scale: RankScale::RAW };
                let start = Instant::now();
                let tuning = Tuning { shape_seeding: false, learned_shape_gain: 0.0, ..Tuning::default() };
                let mut decoder = Decoder::new(tuning);
                let ranked = decoder.decode_ranked(&path[..stroke.len()], &map, 40.0, &[source], 3, 0).unwrap();
                phases[n][1][repetition] = start.elapsed().as_nanos();
                let counts = [decoder.pops as u64, decoder.cells, decoder.remain_cells, decoder.skipped];
                if repetition == 0 { effort[n] = counts; }
                else { assert_eq!(effort[n], counts, "case {n} search effort"); }
                let start = Instant::now();
                let results = decoder.finish(ranked, &map, None, None);
                phases[n][2][repetition] = start.elapsed().as_nanos();
                let start = Instant::now();
                let mut output = String::new();
                for candidate in results.into_iter().filter_map(|candidate| {
                    let word = String::from_utf16(&candidate.word).ok()?;
                    (input_key(&word).as_deref() == Some(word.as_str())).then_some(word)
                }).take(3) {
                    if !output.is_empty() { output.push('\n'); }
                    output.push_str(&candidate);
                }
                phases[n][3][repetition] = start.elapsed().as_nanos();
                assert_eq!(output.as_bytes(), expected[n].as_bytes(), "case {n}");
            }
        }
        println!("warm n=21 per case; phases in ns min/p10/median/p90/max");
        for (n, phase) in phases.iter_mut().enumerate() {
            println!("case {} samples={}: map_and_path={} ranked={} finish={} serialize={} pops/cells/remain/skips={:?}",
                     n + 1, paths[n].len(), profile_stats(&mut phase[0]), profile_stats(&mut phase[1]),
                     profile_stats(&mut phase[2]), profile_stats(&mut phase[3]), effort[n]);
        }
    }

    fn legacy_glide_geometry(
        points: &[WmIosGlidePoint], keys: &[WmIosGlideKey], key_width: f32,
    ) -> Result<KeyMap, i32> {
        if !(3..=GLIDE_MAX_POINTS).contains(&points.len())
            || !(3..=GLIDE_MAX_KEYS).contains(&keys.len())
            || !(8.0..=200.0).contains(&key_width)
        {
            return Err(INVALID);
        }
        let is_coord = |n: f32| n.is_finite() && n.abs() <= 64.0 * key_width;
        if points[0].t_ms != 0 || points[points.len() - 1].t_ms > GLIDE_MAX_MS
            || points.iter().any(|p| !is_coord(p.x) || !is_coord(p.y))
            || points.windows(2).any(|p| p[0].t_ms > p[1].t_ms)
        {
            return Err(INVALID);
        }
        let mut xs = Vec::<f32>::new();
        let mut ys = Vec::<f32>::new();
        let mut codes = Vec::<(i32, i32)>::with_capacity(keys.len());
        for key in keys {
            if !matches!(char::from_u32(key.code_point), Some('a'..='z' | 'á' | 'é' | 'í' | 'ó' | 'ú' | 'ü' | 'ñ'))
                || !is_coord(key.x) || !is_coord(key.y)
            {
                return Err(INVALID);
            }
            let (x, y) = (key.x / key_width, key.y / key_width);
            let index = xs.iter().zip(&ys).position(|(&old_x, &old_y)| {
                (old_x - x).abs() <= 1e-3 && (old_y - y).abs() <= 1e-3
            }).unwrap_or_else(|| {
                let index = xs.len();
                xs.push(x);
                ys.push(y);
                index
            });
            codes.push((key.code_point as i32, index as i32));
        }
        if !(3..=27).contains(&xs.len()) { return Err(INVALID); }
        codes.sort_unstable_by_key(|(cp, _)| *cp);
        if codes.windows(2).any(|pair| pair[0].0 == pair[1].0) { return Err(INVALID); }
        let (code_points, key_of): (Vec<i32>, Vec<i32>) = codes.into_iter().unzip();
        Ok(KeyMap::new(xs, ys, code_points, key_of))
    }

    #[test]
    fn glide_geometry_stack_staging_matches_legacy_map() {
        let default = glide_grid();
        let stroke = glide_stroke(&default, "mañana");
        let mut reversed = default.clone();
        reversed.reverse();
        let mut reordered = default.clone();
        reordered.rotate_left(14);
        let mut near_alias = default.clone();
        near_alias[27].x += 0.02; // 0.0005 key widths, still an alias
        let mut far_alias = default.clone();
        far_alias[27].x += 0.08; // 0.002 key widths, a 28th centre is rejected
        let mut duplicate = default.clone();
        duplicate[27].code_point = duplicate[0].code_point;
        let mut duplicate_at_capacity = default.clone();
        duplicate_at_capacity.resize(GLIDE_MAX_KEYS, default[0]);
        for (name, keys, valid) in [
            ("default", default, true), ("reversed", reversed, true),
            ("reordered", reordered, true), ("near alias", near_alias, true),
            ("far alias", far_alias, false), ("duplicate", duplicate, false),
            ("at input capacity", duplicate_at_capacity, false),
        ] {
            let old = legacy_glide_geometry(&stroke, &keys, 40.0);
            let new = glide_geometry(&stroke, &keys, 40.0);
            assert_eq!(old.is_ok(), valid, "{name}");
            match (old, new) {
                (Err(a), Err(b)) => assert_eq!(a, b, "{name}"),
                (Ok(a), Ok(b)) => {
                    let bits = |xs: &[f32]| xs.iter().map(|x| x.to_bits()).collect::<Vec<_>>();
                    assert_eq!(bits(&a.key_x), bits(&b.key_x), "{name}");
                    assert_eq!(bits(&a.key_y), bits(&b.key_y), "{name}");
                    for cp in 'a'..='z' {
                        assert_eq!(a.key_index(cp as i32), b.key_index(cp as i32), "{name}");
                    }
                    for cp in ['á', 'é', 'í', 'ó', 'ú', 'ü', 'ñ', 'Á', 'Ñ', '0'] {
                        assert_eq!(a.key_index(cp as i32), b.key_index(cp as i32), "{name}");
                    }
                    for from in 0..a.key_count() {
                        for to in 0..a.key_count() {
                            assert_eq!(a.distance(from, to).to_bits(), b.distance(from, to).to_bits(), "{name}");
                        }
                    }
                }
                _ => panic!("mismatched validation: {name}"),
            }
        }
    }

    #[test]
    fn glide_stack_path_and_output_match_previous_vec_version() {
        let keys = glide_grid();
        for word in ["hola", "mañana", "mundo", "café", "árbol"] {
            let stroke = glide_stroke(&keys, word);
            for fill_to_capacity in [false, true] {
                let mut stroke = stroke.clone();
                if fill_to_capacity {
                    let final_point = *stroke.last().unwrap();
                    stroke.resize(GLIDE_MAX_POINTS, final_point);
                }
                let map = legacy_glide_geometry(&stroke, &keys, 40.0).unwrap();
                let heap_path: Vec<_> = stroke.iter().map(|p| Point {
                    x: p.x, y: p.y, t: i64::from(p.t_ms),
                }).collect();
                for limit in 1..=MAX_LIMIT {
                    let source = Source {
                        walker: demo(), log_weight: 0.0, tier: Tier::Dictionary,
                        min_frequency: 0, scale: RankScale::RAW,
                    };
                    let tuning = Tuning { shape_seeding: false, learned_shape_gain: 0.0, ..Tuning::default() };
                    let expected = Decoder::new(tuning)
                        .decode(&heap_path, &map, 40.0, &[source], limit, None, 0)
                        .into_iter().filter_map(|candidate| {
                            let word = String::from_utf16(&candidate.word).ok()?;
                            (input_key(&word).as_deref() == Some(word.as_str())).then_some(word)
                        }).take(limit).collect::<Vec<_>>().join("\n");
                    assert_eq!(glide_with(&stroke, &keys, 40.0, limit, || Some(demo())),
                               Ok(expected), "{word} limit={limit} samples={}", stroke.len());
                }
            }
        }
    }

    #[test]
    fn glide_rejects_bad_bounds_clocks_and_keys() {
        let mut keys = glide_grid();
        let mut stroke = glide_stroke(&keys, "mundo");
        assert!(glide_geometry(&stroke, &keys, f32::NAN).is_err());
        assert!(glide_geometry(&stroke, &keys, 0.01).is_err());
        assert!(glide_geometry(&[stroke[0]; GLIDE_MAX_POINTS + 1], &keys, 40.0).is_err());
        let original = stroke[3];
        stroke[3].t_ms = 0;
        assert!(glide_geometry(&stroke, &keys, 40.0).is_err());
        stroke[3] = original;
        stroke[3].x = f32::INFINITY;
        assert!(glide_geometry(&stroke, &keys, 40.0).is_err());
        stroke[3] = original;
        keys.push(keys[0]);
        assert!(glide_geometry(&stroke, &keys, 40.0).is_err());
        keys.pop();
        assert_eq!(glide_with(&stroke, &keys, 40.0, 4, || Some(demo())), Err(INVALID));
    }

    #[test]
    fn glide_c_abi_keeps_short_output_intact_and_requires_corpus() {
        let keys = glide_grid();
        let points = glide_stroke(&keys, "hola");
        let run = |out: *mut u8, capacity: usize| unsafe {
            wm_ios_es_glide(points.as_ptr(), points.len(), keys.as_ptr(), keys.len(), 40.0, 3, out, capacity)
        };
        let mut out = [0x7e; 386];
        assert_eq!(unsafe {
            wm_ios_es_glide(std::ptr::null(), 3, keys.as_ptr(), keys.len(), 40.0, 3, out.as_mut_ptr(), out.len())
        }, INVALID);
        let count = run(std::ptr::null_mut(), 0);
        if !cfg!(wm_ios_es_dict) {
            assert_eq!(count, NO_CORPUS);
            return;
        }
        assert!(count > 0, "expected candidates from embedded Spanish AOSP: {count}");
        assert_eq!(run(out.as_mut_ptr(), count as usize - 1), NO_SPACE);
        assert!(out.iter().all(|&byte| byte == 0x7e));
        assert_eq!(run(out.as_mut_ptr(), out.len()), count);
        let words = std::str::from_utf8(&out[..count as usize]).unwrap();
        assert!(words.lines().count() <= 3);
        assert!(words.lines().all(|word| input_key(word).as_deref() == Some(word)));
        assert!(out[count as usize..].iter().all(|&byte| byte == 0x7e));
    }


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
    fn stack_completion_matches_legacy_candidate_bytes() {
        static FIXTURE: OnceLock<Dict> = OnceLock::new();
        let words = FIXTURE.get_or_init(|| {
            let trie = PackedTrie::of(&[
                ("café", 100), ("casa", 100), ("caña", 100), ("cana", 67),
                ("école", 90), ("cœur", 80), ("cœurs", 80),
                ("hell", 70), ("hello", 85), ("help", 85), ("held", 85),
                ("abcdefghijklmnopqrstuvwxyzabcdef", 62),
            ]);
            Dict::open(wmdict::write(&trie)).expect("valid fixture")
        });
        for (language, inputs) in [
            (Language::Spanish, ["CA", "CAFE\u{0301}", "CAN\u{0303}", "zz", "abcdefghijklmnopqrstuvwxyzabcdef"]),
            (Language::English, ["he", "HE", "hell", "zz", "abcdefghijklmnopqrstuvwxyzabcdef"]),
            (Language::French, ["E\u{0301}C", "cœ", "CŒUR", "zz", "abcdefghijklmnopqrstuvwxyzabcdef"]),
        ] {
            for input in inputs {
                let key = input_key_for(language, input).unwrap();
                for limit in 1..=MAX_LIMIT {
                    let expected = words.complete(&key, limit).into_iter()
                        .map(|hit| hit.word).collect::<Vec<_>>().join("\n");
                    let mut output = [0x7e; 386];
                    let size = unsafe {
                        ffi_query(
                            |mode, input, limit| query_with(language, mode, input, limit, || Some(words)),
                            1, input.as_ptr(), input.len(), limit, output.as_mut_ptr(), output.len(),
                        )
                    };
                    assert_eq!(size, expected.len() as i32, "{input} limit={limit}");
                    assert_eq!(&output[..size as usize], expected.as_bytes(), "{input} limit={limit}");
                    assert!(output[size as usize..].iter().all(|&byte| byte == 0x7e));
                }
            }
        }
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
        let candidates = query_with(Language::Spanish, 1, "graci", 3, corpus).unwrap();
        assert!(candidates.lines().any(|word| word == "gracias"));
        assert_eq!(query_with(Language::Spanish, 2, "café", 3, corpus).unwrap(), "");
    }

    #[test]
    fn locale_alphabets_and_availability_are_separate() {
        assert_eq!(input_key_for(Language::French, "E\u{0301}cole").as_deref(), Some("école"));
        assert_eq!(input_key_for(Language::French, "cœur").as_deref(), Some("cœur"));
        assert_eq!(input_key_for(Language::French, "mañana"), None);
        assert_eq!(input_key_for(Language::English, "école"), None);
        assert_eq!(wm_ios_has_dictionary(93), 0);
    }

    #[cfg(all(wm_ios_en_dict, wm_ios_fr_dict))]
    #[test]
    fn english_and_french_corpora_are_original_and_isolated() {
        for (language, abi, count, prefix, expected, absent) in [
            (Language::English, 1, 30_000, "helicopt", "helicopter", "école"),
            (Language::French, 2, 45_000, "écol", "école", "helicopter"),
        ] {
            assert_eq!(wm_ios_has_dictionary(abi), 1);
            let words = corpus_for(language).unwrap();
            assert_eq!(words.word_count(), count);
            assert_eq!(query_with(language, 2, expected, 3, || Some(words)).unwrap(), "");
            let mut buffer = [0_u8; 387];
            let length = unsafe {
                wm_ios_query(abi, 1, prefix.as_ptr(), prefix.len(), 3, buffer.as_mut_ptr(), buffer.len())
            };
            assert!(length > 0);
            let completions = std::str::from_utf8(&buffer[..length as usize]).unwrap();
            assert!(completions.lines().any(|word| word == expected));
            assert!(!words.contains(absent));
        }
    }

    #[test]
    fn stack_correction_matches_legacy_candidate_bytes() {
        static FIXTURE: OnceLock<Dict> = OnceLock::new();
        let words = FIXTURE.get_or_init(|| {
            let trie = PackedTrie::of(&[
                ("mundo", 90), ("mando", 80), ("mendo", 71), ("lindo", 45),
                ("café", 100), ("casa", 85), ("cama", 72), ("caña", 98), ("cana", 67),
                ("hell", 30), ("hello", 85), ("help", 90), ("held", 60),
                ("école", 90), ("cœur", 80), ("table", 100), ("tablé", 50),
                ("abcdefghijklmnopqrstuvwxyzabcdef", 62),
            ]);
            Dict::open(wmdict::write(&trie)).expect("valid fixture")
        });
        for (language, inputs) in [
            (Language::Spanish, ["mndo", "cafe", "caa", "cáa", "mañana", "abcdefghijklmnopqrsuuvwxyzabcdef"]),
            (Language::English, ["helo", "helt", "hellp", "hlp", "hello", "abcdefghijklmnopqrsuuvwxyzabcdef"]),
            (Language::French, ["ecole", "écle", "cœu", "tabee", "table", "abcdefghijklmnopqrsuuvwxyzabcdef"]),
        ] {
            let proximity = KeyProximity::of_rows(language.rows());
            for input in inputs {
                let key = input_key_for(language, input).unwrap();
                for limit in 1..=MAX_LIMIT {
                    let expected = if key.chars().count() < 3 || words.contains(&key) {
                        String::new()
                    } else {
                        let source = WalkSource {
                            walker: words, log_weight: 0.0, tier: Tier::Dictionary, scale: RankScale::RAW,
                        };
                        fuzzy::search(&[source], &key, &proximity, 8, &mut Workspace::new(), Some(1), &NO_HABITS)
                            .into_iter().filter(|hit| hit.completed_chars == 0 && (hit.edits == 1 || hit.accents > 0))
                            .take(limit).map(|hit| hit.word).collect::<Vec<_>>().join("\n")
                    };
                    assert_eq!(query_with(language, 2, input, limit, || Some(words)), Ok(expected), "{input} limit={limit}");
                }
            }
        }
    }

    const PROXIMITY_CASES: [(Language, u32, [&str; 8]); 3] = [
        (Language::Spanish, 0, ["mndo", "gracais", "mundo", "cafe", "CAFE\u{0301}", "ñañ", "mu", "xyz"]),
        (Language::English, 1, ["helo", "helt", "hello", "thier", "recieve", "wrold", "he", "zzx"]),
        (Language::French, 2, ["ecole", "écle", "école", "cœu", "tabee", "bonjourr", "bo", "zzx"]),
    ];

    fn fresh_proximity(language: Language) -> KeyProximity {
        KeyProximity::of_rows(language.rows())
    }

    fn compare_proximity<B: AsRef<[u8]> + 'static>(
        language: Language, words: &'static Dict<B>, inputs: [&str; 8],
    ) {
        for input in inputs.into_iter().chain(["", "@hola", &"a".repeat(MAX_LETTERS + 1), &"a".repeat(MAX_BYTES + 1)]) {
            for limit in 0..=MAX_LIMIT + 1 {
                let before = query_with_proximity(language, 2, input, limit, || Some(words), fresh_proximity);
                let after = query_with(language, 2, input, limit, || Some(words));
                assert_eq!(after, before, "input={input} limit={limit}");
            }
        }
    }

    #[test]
    fn cached_proximity_matches_fresh_geometry_and_query() {
        let mut maps = Vec::new();
        for (language, _, inputs) in PROXIMITY_CASES {
            let old = fresh_proximity(language);
            let new = language.proximity();
            assert!(std::ptr::eq(new, language.proximity()));
            assert!(maps.iter().all(|&other| !std::ptr::eq(other, new)));
            maps.push(new);
            assert_eq!(old, *new);
            // KeyProximity::PartialEq doesn’t cover hand assignment.
            for unit in ('a'..='z').chain(['ñ', 'é', 'œ', '@']).map(|ch| ch as u16) {
                assert_eq!(old.hand_of(unit), new.hand_of(unit));
            }
            compare_proximity(language, demo(), inputs);
            if let Some(words) = corpus_for(language) {
                compare_proximity(language, words, inputs);
            }
        }
    }

    // Both paths are benchmarked in the same release build, warmed and alternated.
    // The ignored test is opt-in so regular correctness CI does not time noisy hosts.
    #[test]
    #[ignore = "manual release benchmark; no timing threshold"]
    fn correction_proximity_benchmark() {
        use std::{hint::black_box, time::Instant};

        fn measure<B: AsRef<[u8]> + 'static>(
            language: Language, words: &'static Dict<B>, inputs: [&str; 8], count: usize, fresh: bool,
        ) -> (u128, usize) {
            let mut sum = 0_usize;
            let start = Instant::now();
            for input in inputs.into_iter().cycle().take(count) {
                let input = black_box(input);
                let result = if fresh {
                    query_with_proximity(language, 2, input, 3, || Some(words), fresh_proximity)
                } else {
                    query_with(language, 2, input, 3, || Some(words))
                }.unwrap();
                sum = sum.wrapping_add(black_box(result).len());
            }
            (start.elapsed().as_nanos() / count as u128, sum)
        }

        fn repeated<B: AsRef<[u8]> + 'static>(
            language: Language, label: u32, corpus_label: &str, words: &'static Dict<B>, inputs: [&str; 8],
        ) {
            compare_proximity(language, words, inputs);
            let count = 4096;
            let mut fresh_ns = [0; 9];
            let mut cached_ns = [0; 9];
            for sample in 0..9 {
                let (f, c) = if sample % 2 == 0 {
                    (measure(language, words, inputs, count, true), measure(language, words, inputs, count, false))
                } else {
                    let c = measure(language, words, inputs, count, false);
                    (measure(language, words, inputs, count, true), c)
                };
                assert_eq!(f.1, c.1);
                fresh_ns[sample] = f.0;
                cached_ns[sample] = c.0;
            }
            fresh_ns.sort_unstable();
            cached_ns.sort_unstable();
            println!("locale={label} corpus={corpus_label} samples=9 queries/sample={count} ns/query fresh min/median/max={}/{}/{} cached={}/{}/{}",
                fresh_ns[0], fresh_ns[4], fresh_ns[8], cached_ns[0], cached_ns[4], cached_ns[8]);
        }

        for (language, label, inputs) in PROXIMITY_CASES {
            if let Some(words) = corpus_for(language) {
                repeated(language, label, "production", words, inputs);
            } else {
                repeated(language, label, "demo", demo(), inputs);
            }
        }
    }

    #[test]
    fn borrowed_ascii_key_matches_prior_normalization_and_queries() {
        use std::borrow::Cow::{Borrowed, Owned};
        let limits = [String::from("a").repeat(32), String::from("a").repeat(33),
                      String::from("é").repeat(64), String::from("é").repeat(65)];
        let inputs = ["", "a", "hola", "he", "cafe", "gracais", "café", "CAFE\u{0301}",
                      "CA", "mañana", "cœur", "ß", "İ", "Σ", "a b", "help!", "🙂", "a\0"];
        for (language, _, _) in PROXIMITY_CASES {
            for byte in 0_u8..=127 {
                let input = String::from_utf8(vec![byte]).unwrap();
                let chosen = input_key_for(language, &input);
                assert_eq!(chosen, normalized_key(language, &input));
                assert_eq!(matches!(chosen, Some(Borrowed(_))), byte.is_ascii_lowercase());
            }
            assert!(matches!(input_key_for(language, "abc"), Some(Borrowed("abc"))));
            assert!(matches!(input_key_for(language, "ABC"), Some(Owned(ref key)) if key == "abc"));
            for input in inputs.into_iter().chain(limits.iter().map(String::as_str)) {
                assert_eq!(input_key_for(language, input), normalized_key(language, input));
                for mode in 0..=2 {
                    for limit in 1..=MAX_LIMIT {
                        compare_query_keys(language, mode, input, limit, demo());
                        if let Some(words) = corpus_for(language) {
                            compare_query_keys(language, mode, input, limit, words);
                        }
                    }
                }
            }
        }

        fn compare_query_keys<B: AsRef<[u8]> + 'static>(
            language: Language, mode: u32, input: &str, limit: usize, words: &'static Dict<B>,
        ) {
            assert_eq!(
                query_with(language, mode, input, limit, || Some(words)),
                query_with_key(language, mode, input, limit, || Some(words), Language::proximity, normalized_key),
                "mode={mode} limit={limit}",
            );
        }
    }

    #[test]
    #[ignore = "manual release benchmark; no timing threshold"]
    fn ascii_key_query_benchmark() {
        use std::{hint::black_box, time::Instant};
        fn measure<B: AsRef<[u8]> + 'static>(
            words: &'static Dict<B>, count: usize, legacy: bool,
        ) -> (u128, usize) {
            // Lower-case prefixes, representative of quickly repeated input.
            let inputs = ["a", "ca", "caf", "ho", "hol", "man", "mu", "mun"];
            let mut checksum = 0;
            let start = Instant::now();
            for input in inputs.into_iter().cycle().take(count) {
                let input = black_box(input);
                let result = if legacy {
                    query_with_key(Language::Spanish, 1, input, 3, || Some(words), Language::proximity, normalized_key)
                } else {
                    query_with(Language::Spanish, 1, input, 3, || Some(words))
                }.unwrap();
                checksum += black_box(result).len();
            }
            (start.elapsed().as_nanos() / count as u128, checksum)
        }
        fn repeat<B: AsRef<[u8]> + 'static>(words: &'static Dict<B>, label: &str) {
            let count = 32768;
            let warm_legacy = measure(words, 1024, true);
            let warm_borrowed = measure(words, 1024, false);
            assert_eq!(warm_legacy.1, warm_borrowed.1);
            let mut legacy = [0; 9];
            let mut borrowed = [0; 9];
            for i in 0..9 {
                let (a, b) = if i % 2 == 0 {
                    (measure(words, count, true), measure(words, count, false))
                } else {
                    let b = measure(words, count, false);
                    (measure(words, count, true), b)
                };
                assert_eq!(a.1, b.1);
                legacy[i] = a.0;
                borrowed[i] = b.0;
            }
            legacy.sort_unstable();
            borrowed.sort_unstable();
            println!("es corpus={label} samples=9 queries/sample={count} ns/query legacy min/median/max={}/{}/{} borrowed={}/{}/{}",
                     legacy[0], legacy[4], legacy[8], borrowed[0], borrowed[4], borrowed[8]);
        }
        if let Some(words) = corpus() { repeat(words, "production"); }
        else { repeat(demo(), "demo"); }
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
