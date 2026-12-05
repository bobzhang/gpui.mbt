///|
/// Whether a scalar has the Unicode `Emoji_Presentation` property for the
/// ranges bundled with the SVG renderer.
pub fn is_emoji_presentation(c : Char) -> Bool {
  let code = c.to_int()
  if (code >= 0x231A && code <= 0x231B) ||
    (code >= 0x23E9 && code <= 0x23EC) ||
    code == 0x23F0 ||
    code == 0x23F3 ||
    (code >= 0x25FD && code <= 0x25FE) ||
    (code >= 0x2614 && code <= 0x2615) ||
    (code >= 0x2648 && code <= 0x2653) ||
    code == 0x267F ||
    code == 0x2693 ||
    code == 0x26A1 ||
    (code >= 0x26AA && code <= 0x26AB) ||
    (code >= 0x26BD && code <= 0x26BE) ||
    (code >= 0x26C4 && code <= 0x26C5) ||
    code == 0x26CE ||
    code == 0x26D4 ||
    code == 0x26EA ||
    (code >= 0x26F2 && code <= 0x26F3) ||
    code == 0x26F5 ||
    code == 0x26FA ||
    code == 0x26FD ||
    code == 0x2705 ||
    (code >= 0x270A && code <= 0x270B) ||
    code == 0x2728 ||
    code == 0x274C ||
    code == 0x274E ||
    (code >= 0x2753 && code <= 0x2755) ||
    code == 0x2757 ||
    (code >= 0x2795 && code <= 0x2797) ||
    code == 0x27B0 ||
    code == 0x27BF ||
    (code >= 0x2B1B && code <= 0x2B1C) ||
    code == 0x2B50 ||
    code == 0x2B55 ||
    code == 0x1F004 ||
    code == 0x1F0CF ||
    code == 0x1F18E ||
    (code >= 0x1F191 && code <= 0x1F19A) ||
    (code >= 0x1F1E6 && code <= 0x1F1FF) ||
    code == 0x1F201 ||
    code == 0x1F21A ||
    code == 0x1F22F ||
    (code >= 0x1F232 && code <= 0x1F236) ||
    (code >= 0x1F238 && code <= 0x1F23A) ||
    (code >= 0x1F250 && code <= 0x1F251) ||
    (code >= 0x1F300 && code <= 0x1F320) ||
    (code >= 0x1F32D && code <= 0x1F335) ||
    (code >= 0x1F337 && code <= 0x1F37C) ||
    (code >= 0x1F37E && code <= 0x1F393) ||
    (code >= 0x1F3A0 && code <= 0x1F3CA) ||
    (code >= 0x1F3CF && code <= 0x1F3D3) ||
    (code >= 0x1F3E0 && code <= 0x1F3F0) ||
    code == 0x1F3F4 ||
    (code >= 0x1F3F8 && code <= 0x1F43E) ||
    code == 0x1F440 ||
    (code >= 0x1F442 && code <= 0x1F4FC) ||
    (code >= 0x1F4FF && code <= 0x1F53D) ||
    (code >= 0x1F54B && code <= 0x1F54E) ||
    (code >= 0x1F550 && code <= 0x1F567) ||
    code == 0x1F57A ||
    (code >= 0x1F595 && code <= 0x1F596) ||
    code == 0x1F5A4 ||
    (code >= 0x1F5FB && code <= 0x1F64F) ||
    (code >= 0x1F680 && code <= 0x1F6C5) ||
    code == 0x1F6CC ||
    (code >= 0x1F6D0 && code <= 0x1F6D2) ||
    (code >= 0x1F6D5 && code <= 0x1F6D7) ||
    (code >= 0x1F6DC && code <= 0x1F6DF) ||
    (code >= 0x1F6EB && code <= 0x1F6EC) ||
    (code >= 0x1F6F4 && code <= 0x1F6FC) ||
    (code >= 0x1F7E0 && code <= 0x1F7EB) ||
    code == 0x1F7F0 ||
    (code >= 0x1F90C && code <= 0x1F93A) ||
    (code >= 0x1F93C && code <= 0x1F945) ||
    (code >= 0x1F947 && code <= 0x1F9FF) ||
    (code >= 0x1FA70 && code <= 0x1FAFF) {
    true
  } else {
    false
  }
}

///|
/// A small bundled-font database used by the SVG renderer.
pub struct SvgFontDatabase {
  priv families : Array[String]
  priv generic : Array[(String, String)]
}

///|
pub fn SvgFontDatabase::new_bundled() -> SvgFontDatabase {
  { families: ["IBM Plex Sans", "Lilex"], generic: [], }
}

///|
fn SvgFontDatabase::has_family(self : SvgFontDatabase, name : String) -> Bool {
  self.families.contains(name)
}

///|
/// Resolve a font family name or generic family.
pub fn SvgFontDatabase::query(
  self : SvgFontDatabase,
  family : String,
) -> String? {
  if self.has_family(family) {
    return Some(family)
  }
  for entry in self.generic {
    if entry.0 == family && self.has_family(entry.1) {
      return Some(entry.1)
    }
  }
  None
}

///|
fn SvgFontDatabase::set_generic(
  self : SvgFontDatabase,
  generic : String,
  family : String,
) -> Unit {
  let mut replaced = false
  for index in 0..<self.generic.length() {
    if self.generic[index].0 == generic {
      self.generic[index] = (generic, family)
      replaced = true
    }
  }
  if !replaced {
    self.generic.push((generic, family))
  }
}

///|
/// Point each unresolved generic family at its bundled fallback.
pub fn SvgFontDatabase::fix_generic_font_families(
  self : SvgFontDatabase,
) -> Unit {
  let mappings = [
    ("sans-serif", "IBM Plex Sans"),
    ("serif", "IBM Plex Sans"),
    ("monospace", "Lilex"),
    ("cursive", "IBM Plex Sans"),
    ("fantasy", "IBM Plex Sans"),
  ]
  for entry in mappings {
    match self.query(entry.0) {
      Some(_) => ()
      None => self.set_generic(entry.0, entry.1)
    }
  }
}

///|
/// Whether a bundled face has a glyph for a scalar.
pub fn font_has_char(family : String, c : Char) -> Bool {
  if family == "Lilex" {
    c == '│'
  } else {
    false
  }
}

///|
/// Select the first family with a glyph for the scalar.
pub fn select_emoji_font(c : Char, families : Array[String]) -> String? {
  let mut selected : String? = None
  for family in families {
    if font_has_char(family, c) && selected is None {
      selected = Some(family)
    }
  }
  selected
}
