///|
/// A text stored once and shared with the layout cache.
pub struct SharedTextModel {
  priv id : Int32
  priv text : String
}

///|
pub fn shared_text_model(id : Int32, text : String) -> SharedTextModel {
  { id, text, }
}

///|
pub fn SharedTextModel::id(self : SharedTextModel) -> Int32 {
  self.id
}

///|
pub fn SharedTextModel::text_len(self : SharedTextModel) -> Int32 {
  self.text.length()
}

///|
/// A cached line layout handle.
pub struct LayoutHandle {
  priv id : Int32
  priv text : SharedTextModel
  priv refs : Ref[Int32]
}

///|
fn layout_handle(id : Int32, text : SharedTextModel) -> LayoutHandle {
  { id, text, refs: Ref(1), }
}

///|
pub fn LayoutHandle::id(self : LayoutHandle) -> Int32 {
  self.id
}

///|
pub fn LayoutHandle::text_id(self : LayoutHandle) -> Int32 {
  self.text.id()
}

///|
pub fn LayoutHandle::is_alive(self : LayoutHandle) -> Bool {
  self.refs.val > 0
}

///|
pub fn LayoutHandle::drop_handle(self : LayoutHandle) -> Unit {
  if self.refs.val > 0 {
    self.refs.val = self.refs.val - 1
  }
}

///|
/// A weak reference to a layout.
pub struct WeakLayoutHandle {
  priv refs : Ref[Int32]
}

///|
pub fn LayoutHandle::downgrade(self : LayoutHandle) -> WeakLayoutHandle {
  { refs: self.refs, }
}

///|
pub fn WeakLayoutHandle::upgrade(self : WeakLayoutHandle) -> Bool {
  self.refs.val > 0
}

///|
/// A line layout cache whose current frame is replaced each frame.
pub struct LayoutCacheModel {
  priv current : Array[LayoutHandle]
  priv previous : Array[LayoutHandle]
  priv older : Array[LayoutHandle]
  priv next_id : Ref[Int32]
}

///|
pub fn LayoutCacheModel::new() -> LayoutCacheModel {
  { current: [], previous: [], older: [], next_id: Ref(0), }
}

///|
pub fn LayoutCacheModel::shape(
  self : LayoutCacheModel,
  text : SharedTextModel,
) -> LayoutHandle {
  let handle = layout_handle(self.next_id.val, text)
  self.next_id.val = self.next_id.val + 1
  handle.refs.val = handle.refs.val + 1
  self.current.push(handle)
  handle
}

///|
pub fn LayoutCacheModel::current_text_id(self : LayoutCacheModel) -> Int32 {
  if self.current.length() > 0 {
    self.current[0].text_id()
  } else {
    -1
  }
}

///|
pub fn LayoutCacheModel::finish_frame(self : LayoutCacheModel) -> Unit {
  for handle in self.older {
    handle.drop_handle()
  }
  self.older.clear()
  for handle in self.previous {
    self.older.push(handle)
  }
  self.previous.clear()
  for handle in self.current {
    self.previous.push(handle)
  }
  self.current.clear()
}

///|
/// Whether a break index falls on a grapheme boundary for the fixture clusters.
pub fn grapheme_boundaries(text : String) -> Array[Int32] {
  let characters = text.to_array()
  let boundaries : Array[Int32] = []
  let mut index = 0
  let mut byte_offset = 0
  while index < characters.length() {
    boundaries.push(byte_offset)
    let character = characters[index]
    byte_offset = byte_offset + utf8_len(character)
    index += 1
    let mut consumed_cluster = true
    while consumed_cluster && index < characters.length() {
      consumed_cluster = false
      let next = characters[index]
      let code = next.to_int()
      let previous = characters[index - 1]
      let previous_code = previous.to_int()
      if is_combining_mark(code) ||
        (code >= 0x1F3FB && code <= 0x1F3FF) ||
        previous_code == 0x200D ||
        code == 0x200D ||
        (
          code >= 0x1F1E6 &&
          code <= 0x1F1FF &&
          previous_code >= 0x1F1E6 &&
          previous_code <= 0x1F1FF
        ) {
        byte_offset = byte_offset + utf8_len(next)
        index += 1
        consumed_cluster = true
      }
    }
  }
  boundaries.push(byte_offset)
  boundaries
}

///|
fn is_combining_mark(code : Int32) -> Bool {
  (code >= 0x0300 && code <= 0x036F) || (code >= 0x3099 && code <= 0x309A)
}

///|
fn utf8_len(character : Char) -> Int32 {
  let code = character.to_int()
  if !character.is_bmp() {
    4
  } else if code < 0x80 {
    1
  } else if code < 0x800 {
    2
  } else {
    3
  }
}

///|
/// Emergency wrap breaks for a text and width, constrained to grapheme
/// boundaries. Returns break indices in bytes.
pub fn emergency_breaks(text : String, wrap_width : Double) -> Array[Int32] {
  let boundaries = grapheme_boundaries(text)
  let breaks : Array[Int32] = []
  if boundaries.length() <= 1 {
    return breaks
  }
  // Each character advances 9.6px; wrap at the last boundary that fits.
  let mut current_width = 0.0
  for index in 1..<boundaries.length() {
    let count = index
    current_width = count.to_double() * 9.6
    if current_width > wrap_width {
      breaks.push(boundaries[index - 1])
      current_width = 0.0
    }
  }
  breaks
}
