use std::{collections::HashSet, env, error::Error, fs, path::PathBuf};
use wm_engine::{wmdict::{self, Dict, PackedTrie}, word_key};

#[allow(dead_code)] // The packer only needs the locale alphabet.
#[path = "../locale.rs"]
mod locale;
use locale::Language;

fn main() -> Result<(), Box<dyn Error>> {
    let mut args = env::args_os().skip(1);
    let input = PathBuf::from(args.next().ok_or("missing input path")?);
    let output = PathBuf::from(args.next().ok_or("missing output path")?);
    let locale = args.next().unwrap_or_else(|| "es".into());
    let (language, size, expected_records, expected_words, samples) = match locale.to_str() {
        Some("es") => (Language::Spanish, 3_283_074, 236_193, 50_000, [("gracias", 147), ("café", 127)]),
        Some("en") => (Language::English, 2_002_570, 160_668, 30_000, [("hello", 120), ("world", 145)]),
        Some("fr") => (Language::French, 2_686_055, 190_113, 45_000, [("bonjour", 75), ("école", 139)]),
        _ => return Err("unsupported corpus locale".into()),
    };
    if args.next().is_some() || fs::metadata(&input)?.len() != size {
        return Err("unexpected arguments or corpus length".into());
    }
    let text = fs::read_to_string(input)?;
    let mut seen = HashSet::new();
    let mut entries = Vec::with_capacity(expected_words);
    let mut previous = 255;
    let mut records = 0;
    for (i, line) in text.lines().enumerate() {
        if line.is_empty() || line.starts_with('#') { continue; }
        let (word, rank) = line.rsplit_once(' ').ok_or_else(|| format!("missing rank on line {}", i + 1))?;
        let rank: i32 = rank.parse()?;
        if !(0..=previous).contains(&rank) {
            return Err(format!("invalid rank/order on line {}", i + 1).into());
        }
        previous = rank;
        records += 1;
        if rank == 0 || entries.len() >= expected_words || word.len() > 128 { continue; }
        let key = word_key::of_str(word);
        if key.is_empty() || key.chars().count() > 32 ||
            !key.chars().all(|c| language.accepts(c)) {
            continue;
        }
        if seen.insert(key.clone()) { entries.push((key, rank)); }
    }
    if records != expected_records || entries.len() != expected_words { return Err("wrong corpus row count".into()); }
    let bytes = wmdict::write(&PackedTrie::of(&entries));
    let check = Dict::open(bytes.as_slice()).ok_or("generated trie does not open")?;
    if check.word_count() as usize != expected_words ||
        samples.iter().any(|(word, rank)| check.frequency_of(word) != *rank) {
        return Err("generated trie verification failed".into());
    }
    if bytes.len() > 4 * 1024 * 1024 {
        return Err("packed corpus exceeds the 4 MiB size cap".into());
    }
    use std::io::Write;
    fs::OpenOptions::new().write(true).create_new(true).open(output)?.write_all(&bytes)?;
    println!("{} original AOSP entries: {} packed bytes", expected_words, bytes.len());
    Ok(())
}
