///|
/// A font request keyed by family and weight/style.
#derive(Eq)
pub(all) struct FontKey {
  family : String
  weight : Double?
  italic : Bool
}

///|
pub fn font_key(family : String) -> FontKey {
  { family, weight: None, italic: false, }
}

///|
pub fn FontKey::bold(self : FontKey) -> FontKey {
  { family: self.family, weight: Some(700.0), italic: self.italic, }
}

///|
pub fn FontKey::italic(self : FontKey) -> FontKey {
  { family: self.family, weight: self.weight, italic: true, }
}

///|
priv enum CachedFont {
  FontDirect(Int32)
  FontFallback(Int32)
  FontMissing
}

///|
/// A font-id cache with a fallback stack.
pub struct FontModel {
  priv entries : Array[(FontKey, CachedFont)]
  priv fallback : Array[FontKey]
}

///|
pub fn FontModel::new() -> FontModel {
  {
    entries: [],
    fallback: [
      font_key(".ZedMono"),
      font_key(".ZedSans"),
      font_key("Helvetica"),
      font_key("Segoe UI"),
      font_key("Ubuntu"),
      font_key("Adwaita Sans"),
      font_key("Cantarell"),
      font_key("Noto Sans"),
      font_key("DejaVu Sans"),
      font_key("Arial"),
    ],
  }
}

///|
fn FontModel::find(self : FontModel, font : FontKey) -> CachedFont? {
  for entry in self.entries {
    if entry.0 == font {
      return Some(entry.1)
    }
  }
  None
}

///|
fn FontModel::put(
  self : FontModel,
  font : FontKey,
  cached : CachedFont,
) -> Unit {
  let mut replaced = false
  for index in 0..<self.entries.length() {
    if self.entries[index].0 == font {
      self.entries[index] = (font, cached)
      replaced = true
    }
  }
  if !replaced {
    self.entries.push((font, cached))
  }
}

///|
pub fn FontModel::insert_missing(self : FontModel, font : FontKey) -> Unit {
  self.put(font, FontMissing)
}

///|
pub fn FontModel::insert_direct(
  self : FontModel,
  font : FontKey,
  id : Int32,
) -> Unit {
  self.put(font, FontDirect(id))
}

///|
fn FontModel::lookup(self : FontModel, candidate : FontKey) -> Int32? {
  match self.find(candidate) {
    Some(FontDirect(id)) => Some(id)
    Some(FontFallback(_)) => None
    Some(FontMissing) => None
    None => None
  }
}

///|
/// Resolve a font, falling back through the stack. `None` when nothing resolves.
pub fn FontModel::resolve(self : FontModel, font : FontKey) -> Int32? {
  match self.find(font) {
    Some(FontDirect(id)) => return Some(id)
    Some(FontFallback(id)) => return Some(id)
    _ => ()
  }
  let mut found : Int32? = None
  for candidate in self.fallback {
    match self.lookup(candidate) {
      Some(id) =>
        if found is None {
          found = Some(id)
          self.put(font, FontFallback(id))
        }
      None => ()
    }
  }
  found
}

///|
/// The direct font registered for an id, if any.
pub fn FontModel::get_font_for_id(self : FontModel, id : Int32) -> FontKey? {
  for entry in self.entries {
    match entry.1 {
      FontDirect(font_id) => if font_id == id { return Some(entry.0) }
      _ => ()
    }
  }
  None
}

///|
pub fn FontModel::mark_fallbacks_missing(self : FontModel) -> Unit {
  for font in self.fallback {
    self.insert_missing(font)
  }
}

///|
pub fn FontModel::clear_fallback_stack(self : FontModel) -> Unit {
  self.fallback.clear()
}

///|
/// A strong text-system handle with an explicit reference count.
pub struct SharedTextSystem {
  priv refs : Ref[Int32]
}

///|
pub fn shared_text_system() -> SharedTextSystem {
  { refs: Ref(1), }
}

///|
pub fn SharedTextSystem::strong_count(self : SharedTextSystem) -> Int32 {
  self.refs.val
}

///|
pub fn SharedTextSystem::drop_strong(self : SharedTextSystem) -> Unit {
  self.refs.val = self.refs.val - 1
}

///|
pub fn SharedTextSystem::downgrade(self : SharedTextSystem) -> WeakTextSystem {
  { refs: self.refs, }
}

///|
/// A non-owning text-system handle.
pub struct WeakTextSystem {
  priv refs : Ref[Int32]
}

///|
pub fn WeakTextSystem::upgrade(self : WeakTextSystem) -> Bool {
  self.refs.val > 0
}

///|
/// A pooled line wrapper that never retains the text system.
pub struct PooledLineWrapper {
  priv used : Ref[Bool]
}

///|
pub fn SharedTextSystem::line_wrapper(
  self : SharedTextSystem,
) -> PooledLineWrapper {
  ignore(self)
  { used: Ref(false), }
}

///|
pub fn PooledLineWrapper::wrap_line(
  self : PooledLineWrapper,
  text : String,
) -> Int32 {
  self.used.val = true
  text.length()
}

///|
/// A grapheme that exhausted font fallback.
#derive(Eq)
pub(all) struct MissingGlyphEntry {
  grapheme : String
  class : String
}

///|
pub fn missing_glyph_entry(
  grapheme : String,
  class : String,
) -> MissingGlyphEntry {
  { grapheme, class, }
}

///|
/// A bounded missing-glyph reporting channel.
pub struct MissingGlyphChannel {
  priv pending : Array[MissingGlyphEntry]
  priv reported : Array[MissingGlyphEntry]
  priv reported_order : Array[String]
  priv closed : Ref[Bool]
  priv capacity : Int32
}

///|
pub fn missing_glyph_channel() -> MissingGlyphChannel {
  {
    pending: [],
    reported: [],
    reported_order: [],
    closed: Ref(false),
    capacity: 1024,
  }
}

///|
pub fn MissingGlyphChannel::report(
  self : MissingGlyphChannel,
  glyphs : Array[MissingGlyphEntry],
) -> Unit {
  if self.closed.val {
    return
  }
  for glyph in glyphs {
    if !self.pending.contains(glyph) {
      if self.pending.length() >= self.capacity.to_int() {
        break
      }
      self.pending.push(glyph)
    }
  }
}

///|
/// Drain the pending reports into the receiver state.
pub fn MissingGlyphChannel::receive(
  self : MissingGlyphChannel,
) -> Array[MissingGlyphEntry] {
  if self.closed.val {
    return []
  }
  let accepted : Array[MissingGlyphEntry] = []
  let mut taken = 0
  let batch = self.pending.copy()
  self.pending.clear()
  for glyph in batch {
    if taken >= self.capacity.to_int() {
      break
    }
    taken += 1
    if self.reported.contains(glyph) {
      continue
    }
    self.reported.push(glyph)
    self.reported_order.push(glyph.grapheme)
    accepted.push(glyph)
    if self.reported.length() > self.capacity.to_int() {
      let expired = self.reported_order.remove(0)
      let mut index = 0
      while index < self.reported.length() {
        if self.reported[index].grapheme == expired {
          ignore(self.reported.remove(index))
          break
        }
        index += 1
      }
    }
  }
  accepted
}

///|
pub fn MissingGlyphChannel::drop_receiver(self : MissingGlyphChannel) -> Unit {
  self.closed.val = true
  self.pending.clear()
  self.reported.clear()
  self.reported_order.clear()
}

///|
pub fn MissingGlyphChannel::sender_closed(self : MissingGlyphChannel) -> Bool {
  self.closed.val
}

///|
pub fn MissingGlyphChannel::sender_empty(self : MissingGlyphChannel) -> Bool {
  self.pending.length() == 0
}

///|
pub fn MissingGlyphChannel::reported_len(self : MissingGlyphChannel) -> Int32 {
  self.reported.length()
}

///|
pub fn MissingGlyphChannel::reported_order_len(
  self : MissingGlyphChannel,
) -> Int32 {
  self.reported_order.length()
}

///|
pub fn MissingGlyphChannel::reported_contains(
  self : MissingGlyphChannel,
  glyph : MissingGlyphEntry,
) -> Bool {
  self.reported.contains(glyph)
}
