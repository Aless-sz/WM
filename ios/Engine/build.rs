use std::{env, fs, path::PathBuf};

fn main() {
    println!("cargo:rerun-if-env-changed=WM_IOS_ES_DICT");
    println!("cargo:rustc-check-cfg=cfg(wm_ios_es_dict)");
    if let Some(path) = env::var_os("WM_IOS_ES_DICT") {
        let path = PathBuf::from(path).canonicalize().expect("path to packed Spanish corpus");
        println!("cargo:rerun-if-changed={}", path.display());
        let dst = PathBuf::from(env::var_os("OUT_DIR").unwrap()).join("es_aosp.wmdict");
        fs::copy(path, dst).expect("copy packed Spanish corpus");
        println!("cargo:rustc-cfg=wm_ios_es_dict");
    }
}
