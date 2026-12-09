use std::{collections::HashSet, env, error::Error, fs, path::PathBuf};
use wm_engine::{wmdict::{self, Dict, PackedTrie}, word_key};

const LIMIT: usize = 50_000;

fn main() -> Result<(), Box<dyn Error>> {
    let mut args = env::args_os().skip(1);
    let input = PathBuf::from(args.next().ok_or("missing input path")?);
    let output = PathBuf::from(args.next().ok_or("missing output path")?);
    if args.next().is_some() || fs::metadata(&input)?.len() != 3_283_074 {
        return Err("unexpected arguments or Spanish corpus length".into());
    }
    let text = fs::read_to_string(input)?;
    let mut seen = HashSet::new();
    let mut entries = Vec::with_capacity(LIMIT);
    let mut previous = 255;
    let mut records = 0;
    for (i, line) in text.lines().enumerate() {
        if line.is_empty() || line.starts_with('#') { continue; }
        let (word, rank) = line.rsplit_once(' ').ok_or_else(|| format!("missing rank on line {}", i + 1))?;
        let rank: i32 = rank.parse()?;
        if !(1..=previous).contains(&rank) {
            return Err(format!("invalid rank/order on line {}", i + 1).into());
        }
        previous = rank;
        records += 1;
        if entries.len() >= LIMIT || word.len() > 128 { continue; }
        let key = word_key::of_str(word);
        if key.is_empty() || key.chars().count() > 32 ||
            !key.chars().all(|c| matches!(c, 'a'..='z' | 'á' | 'é' | 'í' | 'ó' | 'ú' | 'ü' | 'ñ')) {
            continue;
        }
        if seen.insert(key.clone()) { entries.push((key, rank)); }
    }
    if records != 236_193 || entries.len() != LIMIT { return Err("wrong Spanish corpus row count".into()); }
    let bytes = wmdict::write(&PackedTrie::of(&entries));
    let check = Dict::open(bytes.as_slice()).ok_or("generated trie does not open")?;
    if check.word_count() as usize != LIMIT || check.frequency_of("gracias") != 147 ||
        check.frequency_of("café") != 127 {
        return Err("generated trie verification failed".into());
    }
    fs::write(output, &bytes)?;
    println!("{} original AOSP entries: {} packed bytes", LIMIT, bytes.len());
    Ok(())
}
