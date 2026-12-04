///|
/// A boundary at which a line was wrapped: the run and glyph just before the
/// wrap.
#derive(Eq)
pub(all) struct WrapBoundary {
  run_ix : Int32
  glyph_ix : Int32
}

///|
/// The byte offsets in `text` at which a line break is allowed. The list always
/// starts at 0 and ends at the text length.
fn layout_break_indices(text : String) -> Array[Int32] {
  let result : Array[Int32] = [0]
  let mut offset = 0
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
    offset = offset + len
    if is_break_after(ch.to_int()) && !is_closing_punctuation(ch.to_int()) {
      if result[result.length() - 1] != offset {
        result.push(offset)
      }
    }
  }
  if result[result.length() - 1] != text.length() {
    result.push(text.length())
  }
  result
}

///|
/// Compute the glyph boundaries at which this layout wraps to `wrap_width`.
/// Break opportunities inside one shaped cluster are ignored.
pub fn LineLayout::compute_wrap_boundaries(
  self : LineLayout,
  text : String,
  wrap_width : Double,
  max_lines : Int32?,
) -> Array[WrapBoundary] {
  let boundaries : Array[WrapBoundary] = []
  let break_indices = layout_break_indices(text)
  let glyph_indices : Array[Int32] = []
  for run in self.runs {
    for glyph in run.glyphs {
      glyph_indices.push(glyph.index)
    }
  }
  let filtered_breaks : Array[Int32] = []
  for index in break_indices {
    if glyph_indices.contains(index) {
      filtered_breaks.push(index)
    }
  }
  let glyphs : Array[(WrapBoundary, Int32, Double)] = []
  let mut previous_index : Int32? = None
  for run_ix = 0; run_ix < self.runs.length(); run_ix = run_ix + 1 {
    let run = self.runs[run_ix]
    for glyph_ix = 0; glyph_ix < run.glyphs.length(); glyph_ix = glyph_ix + 1 {
      let glyph = run.glyphs[glyph_ix]
      if previous_index != Some(glyph.index) {
        glyphs.push(({ run_ix, glyph_ix, }, glyph.index, glyph.x))
      }
      previous_index = Some(glyph.index)
    }
  }
  let mut current_segment : (Int32, Int32)? = None
  let mut last_candidate_ix : WrapBoundary? = None
  let mut last_candidate_x = 0.0
  let mut last_boundary : WrapBoundary = { run_ix: 0, glyph_ix: 0, }
  let mut last_boundary_x = 0.0
  let mut glyph_index = 0
  while glyph_index < glyphs.length() {
    let (boundary, index, x) = glyphs[glyph_index]
    let byte = text_byte_at(text, index)
    if byte == 10 {
      glyph_index = glyph_index + 1
      continue
    }
    if byte != 32 {
      let inside = match current_segment {
        Some((start, end)) => start <= index && index < end
        None => false
      }
      if !inside {
        let mut segment = 0
        while segment < filtered_breaks.length() &&
              filtered_breaks[segment] <= index {
          segment = segment + 1
        }
        if current_segment != None {
          last_candidate_ix = Some(boundary)
          last_candidate_x = x
        }
        let start = if segment > 0 { filtered_breaks[segment - 1] } else { 0 }
        let end = if segment < filtered_breaks.length() {
          filtered_breaks[segment]
        } else {
          text.length()
        }
        current_segment = Some((start, end))
      }
    }
    let next_x = if glyph_index + 1 < glyphs.length() {
      glyphs[glyph_index + 1].2
    } else {
      self.width
    }
    let width = next_x - last_boundary_x
    if width > wrap_width &&
      (
        boundary.run_ix > last_boundary.run_ix ||
        (
          boundary.run_ix == last_boundary.run_ix &&
          boundary.glyph_ix > last_boundary.glyph_ix
        )
      ) {
      let limited = match max_lines {
        Some(max) => boundaries.length() >= max - 1
        None => false
      }
      if limited {
        break
      }
      match last_candidate_ix {
        Some(candidate) => {
          last_boundary = candidate
          last_boundary_x = last_candidate_x
          last_candidate_ix = None
        }
        None => {
          last_boundary = boundary
          last_boundary_x = x
        }
      }
      boundaries.push(last_boundary)
    }
    glyph_index = glyph_index + 1
  }
  boundaries
}

///|
fn text_byte_at(text : String, byte_index : Int32) -> Int32 {
  let mut offset = 0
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
    if offset == byte_index {
      return if ch.is_bmp() { ch.to_int() } else { 0 }
    }
    offset = offset + len
  }
  0
}

///|
/// Apply a fixed cell width to a layout: base glyphs snap to the cell grid when
/// they drift more than one pixel, and combining marks follow their base.
pub fn LineLayout::apply_force_width(
  self : LineLayout,
  force_width : Double,
) -> LineLayout {
  let mut glyph_pos = 0
  let mut last_base_shaped_x = -1.0e300
  let mut last_base_actual_x = 0.0
  let runs : Array[ShapedRun] = []
  for run in self.runs {
    let glyphs : Array[Glyph] = []
    for glyph in run.glyphs {
      let shaped_x = glyph.x
      if shaped_x > last_base_shaped_x + force_width * 0.5 {
        let forced_x = glyph_pos.to_double() * force_width
        let actual_x = if (shaped_x - forced_x).abs() > 1.0 {
          forced_x
        } else {
          shaped_x
        }
        last_base_shaped_x = shaped_x
        last_base_actual_x = actual_x
        glyph_pos = glyph_pos + 1
        glyphs.push({ ..glyph, x: actual_x, })
      } else {
        glyphs.push({
          ..glyph,
          x: last_base_actual_x + (shaped_x - last_base_shaped_x),
        })
      }
    }
    runs.push({ font_id: run.font_id, glyphs, })
  }
  { ..self, runs, }
}
