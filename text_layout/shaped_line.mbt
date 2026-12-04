///|
/// A glyph in a shaped run. `x`/`y` are pixels relative to the line origin and
/// `index` is the UTF-8 byte offset in the line text.
#derive(Eq)
pub(all) struct Glyph {
  id : Int32
  x : Double
  y : Double
  index : Int32
  is_emoji : Bool
}

///|
pub fn Glyph::new(id : Int32, x : Double, y : Double, index : Int32) -> Glyph {
  { id, x, y, index, is_emoji: false, }
}

///|
#derive(Eq)
pub(all) struct ShapedRun {
  font_id : Int32
  glyphs : Array[Glyph]
}

///|
#derive(Eq)
pub(all) struct LineLayout {
  font_size : Double
  width : Double
  ascent : Double
  descent : Double
  len : Int32
  runs : Array[ShapedRun]
}

///|
pub fn LineLayout::new(
  font_size : Double,
  width : Double,
  ascent : Double,
  descent : Double,
  len : Int32,
  runs : Array[ShapedRun],
) -> LineLayout {
  { font_size, width, ascent, descent, len, runs, }
}

///|
/// The x advance at a byte index: the first glyph with an index at or past the
/// boundary, or the full line width.
pub fn LineLayout::x_for_index(self : LineLayout, index : Int32) -> Double {
  for run in self.runs {
    for glyph in run.glyphs {
      if glyph.index >= index {
        return glyph.x
      }
    }
  }
  self.width
}

///|
/// Split this layout at a UTF-8 byte index. The prefix keeps original glyph
/// positions; the suffix is shifted left by the split advance and its glyph
/// indices are rebased to zero.
pub fn LineLayout::split_at(
  self : LineLayout,
  byte_index : Int32,
) -> (LineLayout, LineLayout) {
  let x_offset = self.x_for_index(byte_index)
  let left_runs : Array[ShapedRun] = []
  let right_runs : Array[ShapedRun] = []
  for run in self.runs {
    let mut split_pos = 0
    while split_pos < run.glyphs.length() &&
          run.glyphs[split_pos].index < byte_index {
      split_pos = split_pos + 1
    }
    if split_pos > 0 {
      let glyphs : Array[Glyph] = []
      let mut i = 0
      while i < split_pos {
        glyphs.push(run.glyphs[i])
        i = i + 1
      }
      left_runs.push({ font_id: run.font_id, glyphs, })
    }
    if split_pos < run.glyphs.length() {
      let glyphs : Array[Glyph] = []
      let mut i = split_pos
      while i < run.glyphs.length() {
        let glyph = run.glyphs[i]
        glyphs.push({
          id: glyph.id,
          x: glyph.x - x_offset,
          y: glyph.y,
          index: glyph.index - byte_index,
          is_emoji: glyph.is_emoji,
        })
        i = i + 1
      }
      right_runs.push({ font_id: run.font_id, glyphs, })
    }
  }
  let left = {
    font_size: self.font_size,
    width: x_offset,
    ascent: self.ascent,
    descent: self.descent,
    runs: left_runs,
    len: byte_index,
  }
  let right = {
    font_size: self.font_size,
    width: self.width - x_offset,
    ascent: self.ascent,
    descent: self.descent,
    runs: right_runs,
    len: self.len - byte_index,
  }
  (left, right)
}

///|
/// A text decoration run over a byte range.
#derive(Eq)
pub(all) struct DecorationRun {
  len : Int32
  color : Int32
  background_color : Int32?
  underline : Bool
  strikethrough : Bool
}

///|
/// A shaped line with its text and decoration runs.
pub struct ShapedLine {
  layout : LineLayout
  text : String
  decorations : Array[DecorationRun]
}

///|
pub fn ShapedLine::new(
  layout : LineLayout,
  text : String,
  decorations : Array[DecorationRun],
) -> ShapedLine {
  { layout, text, decorations, }
}

///|
pub fn ShapedLine::len(self : ShapedLine) -> Int32 {
  self.layout.len
}

///|
pub fn ShapedLine::width(self : ShapedLine) -> Double {
  self.layout.width
}

///|
pub fn ShapedLine::layout(self : ShapedLine) -> LineLayout {
  self.layout
}

///|
pub fn ShapedLine::text(self : ShapedLine) -> String {
  self.text
}

///|
pub fn ShapedLine::decorations(self : ShapedLine) -> Array[DecorationRun] {
  self.decorations
}

///|
pub fn ShapedLine::split_at(
  self : ShapedLine,
  byte_index : Int32,
) -> (ShapedLine, ShapedLine) {
  let (left_layout, right_layout) = self.layout.split_at(byte_index)
  let left_decorations : Array[DecorationRun] = []
  let right_decorations : Array[DecorationRun] = []
  let mut decoration_offset = 0
  for decoration in self.decorations {
    let run_end = decoration_offset + decoration.len
    if run_end <= byte_index {
      left_decorations.push(decoration)
    } else if decoration_offset >= byte_index {
      right_decorations.push(decoration)
    } else {
      left_decorations.push({
        ..decoration,
        len: byte_index - decoration_offset,
      })
      right_decorations.push({ ..decoration, len: run_end - byte_index, })
    }
    decoration_offset = run_end
  }
  let left_text = if byte_index == self.text.length() {
    self.text
  } else {
    shaped_slice_bytes(self.text, 0, byte_index)
  }
  let right_text = if byte_index == 0 {
    self.text
  } else {
    shaped_slice_bytes(self.text, byte_index, shaped_byte_length(self.text))
  }
  (
    ShapedLine::new(left_layout, left_text, left_decorations),
    ShapedLine::new(right_layout, right_text, right_decorations),
  )
}

///|
fn shaped_byte_length(text : String) -> Int32 {
  let mut length = 0
  for ch in text {
    if !ch.is_bmp() {
      length = length + 4
    } else {
      let code = ch.to_int()
      if code < 0x80 {
        length = length + 1
      } else if code < 0x800 {
        length = length + 2
      } else {
        length = length + 3
      }
    }
  }
  length
}

///|
fn shaped_slice_bytes(
  text : String,
  start_byte : Int32,
  end_byte : Int32,
) -> String {
  let total = shaped_byte_length(text)
  let start = if start_byte < 0 {
    0
  } else if start_byte > total {
    total
  } else {
    start_byte
  }
  let end = if end_byte < 0 {
    0
  } else if end_byte > total {
    total
  } else {
    end_byte
  }
  if start >= end {
    return ""
  }
  let mut byte_offset = 0
  let mut start_unit : Int32? = None
  let mut end_unit = 0
  for ch in text {
    if byte_offset == start {
      start_unit = Some(end_unit)
    }
    byte_offset = byte_offset +
      (if !ch.is_bmp() {
        4
      } else {
        let code = ch.to_int()
        if code < 0x80 {
          1
        } else if code < 0x800 {
          2
        } else {
          3
        }
      })
    end_unit = end_unit + (if ch.is_bmp() { 1 } else { 2 })
    if byte_offset == end {
      break
    }
  }
  match start_unit {
    Some(start) => text[start:end_unit].to_owned()
    None => ""
  }
}

///|
pub struct CursorState {
  mut byte_index : Int32
  mut run_index : Int32
  mut glyph_index : Int32
  mut decoration_index : Int32
  mut decoration_offset : Int32
  mut x_offset : Double
}

///|
/// Incrementally splits a shaped line at increasing UTF-8 byte boundaries.
pub struct ShapedLineCursor {
  line : ShapedLine
  state : Ref[CursorState]
  unordered_remainder : Ref[ShapedLine?]
}

///|
pub fn ShapedLine::cursor(self : ShapedLine) -> ShapedLineCursor {
  let mut ordered = true
  let mut last = -1
  for run in self.layout.runs {
    for glyph in run.glyphs {
      if glyph.index < last {
        ordered = false
      }
      last = glyph.index
    }
  }
  {
    line: self,
    state: Ref({
      byte_index: 0,
      run_index: 0,
      glyph_index: 0,
      decoration_index: 0,
      decoration_offset: 0,
      x_offset: 0.0,
    }),
    unordered_remainder: Ref(if ordered { None } else { Some(self) }),
  }
}

///|
/// Whether the next boundary is acceptable: non-decreasing, within the line,
/// and on a UTF-8 character boundary.
pub fn ShapedLineCursor::validate(
  self : ShapedLineCursor,
  byte_index : Int32,
) -> Bool {
  let state = self.state.val
  if byte_index < state.byte_index || byte_index > self.line.len() {
    return false
  }
  let mut offset = 0
  for ch in self.line.text {
    if offset == byte_index {
      return true
    }
    offset = offset +
      (if !ch.is_bmp() {
        4
      } else {
        let code = ch.to_int()
        if code < 0x80 {
          1
        } else if code < 0x800 {
          2
        } else {
          3
        }
      })
  }
  byte_index == offset
}

///|
/// The original line's x position at the current boundary.
pub fn ShapedLineCursor::x_offset(self : ShapedLineCursor) -> Double {
  self.state.val.x_offset
}

///|
/// Take the bytes since the previous boundary. The caller must pass a boundary
/// accepted by `validate`.
pub fn ShapedLineCursor::take_until(
  self : ShapedLineCursor,
  byte_index : Int32,
) -> ShapedLine {
  let state = self.state.val
  let previous_index = state.byte_index
  let previous_x = state.x_offset
  match self.unordered_remainder.val {
    Some(remainder) => {
      let (piece, rest) = remainder.split_at(byte_index - previous_index)
      self.unordered_remainder.val = Some(rest)
      state.byte_index = byte_index
      state.x_offset = self.line.layout.x_for_index(byte_index)
      piece
    }
    None => {
      let runs : Array[ShapedRun] = []
      let mut next_x = self.line.layout.width
      while state.run_index < self.line.layout.runs.length() {
        let run = self.line.layout.runs[state.run_index]
        let start = state.glyph_index
        while state.glyph_index < run.glyphs.length() &&
              run.glyphs[state.glyph_index].index < byte_index {
          state.glyph_index = state.glyph_index + 1
        }
        let end = state.glyph_index
        if start < end {
          let glyphs : Array[Glyph] = []
          let mut i = start
          while i < end {
            let glyph = run.glyphs[i]
            glyphs.push({
              id: glyph.id,
              x: glyph.x - previous_x,
              y: glyph.y,
              index: glyph.index - previous_index,
              is_emoji: glyph.is_emoji,
            })
            i = i + 1
          }
          runs.push({ font_id: run.font_id, glyphs, })
        }
        if state.glyph_index < run.glyphs.length() {
          next_x = run.glyphs[state.glyph_index].x
          break
        }
        state.run_index = state.run_index + 1
        state.glyph_index = 0
      }
      let decorations : Array[DecorationRun] = []
      while state.decoration_index < self.line.decorations.length() {
        let decoration = self.line.decorations[state.decoration_index]
        if !(state.decoration_offset < byte_index ||
          (decoration.len == 0 && state.decoration_offset == byte_index)) {
          break
        }
        let end = state.decoration_offset + decoration.len
        let start = if state.decoration_offset > previous_index {
          state.decoration_offset
        } else {
          previous_index
        }
        let boundary = if end < byte_index { end } else { byte_index }
        let len = boundary - start
        if len > 0 || decoration.len == 0 {
          decorations.push({ ..decoration, len, })
        }
        if end <= byte_index {
          state.decoration_index = state.decoration_index + 1
          state.decoration_offset = end
        } else {
          break
        }
      }
      state.byte_index = byte_index
      state.x_offset = next_x
      let layout = LineLayout::new(
        self.line.layout.font_size,
        next_x - previous_x,
        self.line.layout.ascent,
        self.line.layout.descent,
        byte_index - previous_index,
        runs,
      )
      ShapedLine::new(
        layout,
        shaped_slice_bytes(self.line.text, previous_index, byte_index),
        decorations,
      )
    }
  }
}
