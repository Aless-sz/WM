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

    pub fn rows(self) -> &'static [&'static str] {
        match self {
            Self::Spanish => &["qwertyuiop", "asdfghjklñ", "zxcvbnm"],
            Self::English => &["qwertyuiop", "asdfghjkl", "zxcvbnm"],
            Self::French => &["azertyuiop", "qsdfghjklm", "wxcvbn"],
        }
    }
}
