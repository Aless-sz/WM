use std::sync::OnceLock;
use wm_engine::proximity::KeyProximity;

#[derive(Clone, Copy)]
pub enum Language { Spanish, English, French }

impl Language {
    pub fn from_abi(value: u32) -> Option<Self> {
        match value {
            0 => Some(Self::Spanish), 1 => Some(Self::English), 2 => Some(Self::French), _ => None,
        }
    }

    pub fn accepts(self, c: char) -> bool {
        c.is_ascii_lowercase() || match self {
            Self::Spanish => "áéíóúüñ".contains(c),
            Self::English => false,
            Self::French => "àâæçéèêëîïôœùûüÿ".contains(c),
        }
    }

    /// Reuse static layout geometry only; no text, scores or per-call traversal.
    pub fn proximity(self) -> &'static KeyProximity {
        static ES: OnceLock<KeyProximity> = OnceLock::new();
        static EN: OnceLock<KeyProximity> = OnceLock::new();
        static FR: OnceLock<KeyProximity> = OnceLock::new();
        let slot = match self {
            Self::Spanish => &ES,
            Self::English => &EN,
            Self::French => &FR,
        };
        slot.get_or_init(|| KeyProximity::of_rows(self.rows()))
    }

    pub fn rows(self) -> &'static [&'static str] {
        match self {
            Self::Spanish => &["qwertyuiop", "asdfghjklñ", "zxcvbnm"],
            Self::English => &["qwertyuiop", "asdfghjkl", "zxcvbnm"],
            Self::French => &["azertyuiop", "qsdfghjklm", "wxcvbn"],
        }
    }
}
