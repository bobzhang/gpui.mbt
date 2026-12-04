///|
/// A shaped line that has been wrapped to fit a width.
pub struct WrappedLineLayout {
  unwrapped : LineLayout
  boundaries : Array[WrapBoundary]
  wrap_width : Double?
}

///|
pub fn WrappedLineLayout::unwrapped(self : WrappedLineLayout) -> LineLayout {
  self.unwrapped
}

///|
pub fn WrappedLineLayout::wrap_boundaries(
  self : WrappedLineLayout,
) -> Array[WrapBoundary] {
  self.boundaries
}

///|
pub fn WrappedLineLayout::wrap_width(self : WrappedLineLayout) -> Double? {
  self.wrap_width
}

///|
/// A cache of wrapped line layouts. The layout source uses the same synthetic
/// metrics as the test text system: one uniformly spaced glyph per character.
pub struct LineLayoutCache {
  cache : Map[String, WrappedLineLayout]
}

///|
pub fn LineLayoutCache::new() -> LineLayoutCache {
  { cache: Map([]), }
}

///|
fn cache_key(
  text : String,
  font_size : Double,
  wrap_width : Double?,
  max_lines : Int32?,
  force_width : Double?,
) -> String {
  let normalized_width = match wrap_width {
    Some(width) => if width == 0.0 { "0" } else { "\{width}" }
    None => "none"
  }
  let normalized_max = match max_lines {
    Some(max) => "\{max}"
    None => "none"
  }
  let normalized_force = match force_width {
    Some(force) => "\{force}"
    None => "none"
  }
  "\{text}|\{font_size}|\{normalized_width}|\{normalized_max}|\{normalized_force}"
}

///|
/// Synthesize a shaped layout for `text` with the test text system's uniform
/// glyph advance (`font_size * 0.6` per character).
pub fn synthetic_line_layout(text : String, font_size : Double) -> LineLayout {
  let advance = font_size * 0.6
  let glyphs : Array[Glyph] = []
  let mut offset = 0
  let mut x = 0.0
  for ch in text {
    let len = if !ch.is_bmp() {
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
    }
    glyphs.push(Glyph::new(0, x, 0.0, offset))
    offset = offset + len
    x = x + advance
  }
  LineLayout::new(font_size, x, font_size * 0.8, font_size * 0.2, offset, [
    { font_id: 1, glyphs, },
  ])
}

///|
/// Shape and wrap `text`, caching the result.
pub fn LineLayoutCache::layout_wrapped_line(
  self : LineLayoutCache,
  text : String,
  font_size : Double,
  wrap_width : Double?,
  max_lines : Int32?,
  force_width : Double?,
) -> WrappedLineLayout {
  let key = cache_key(text, font_size, wrap_width, max_lines, force_width)
  match self.cache.get(key) {
    Some(layout) => layout
    None => {
      let mut layout = synthetic_line_layout(text, font_size)
      match force_width {
        Some(force) => layout = layout.apply_force_width(force)
        None => ()
      }
      let boundaries = match wrap_width {
        Some(width) => layout.compute_wrap_boundaries(text, width, max_lines)
        None => []
      }
      let wrapped = { unwrapped: layout, boundaries, wrap_width, }
      self.cache[key] = wrapped
      wrapped
    }
  }
}
