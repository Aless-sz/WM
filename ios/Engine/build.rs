use std::{env, fs, path::PathBuf};

fn main() {
    for lang in ["es", "en", "fr"] {
        let var = format!("WM_IOS_{}_DICT", lang.to_ascii_uppercase());
        let cfg = format!("wm_ios_{lang}_dict");
        println!("cargo:rerun-if-env-changed={var}");
        println!("cargo:rustc-check-cfg=cfg({cfg})");
        let Some(path) = env::var_os(&var) else { continue };
        let path = PathBuf::from(path).canonicalize().expect("path to packed corpus");
        println!("cargo:rerun-if-changed={}", path.display());
        let dst = PathBuf::from(env::var_os("OUT_DIR").unwrap()).join(format!("{lang}_aosp.wmdict"));
        fs::copy(path, dst).expect("copy packed corpus");
        println!("cargo:rustc-cfg={cfg}");
    }
}
