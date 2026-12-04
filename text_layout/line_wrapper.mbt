///|
/// A fragment of a line that can be wrapped.
pub(all) enum LineFragment {
  Text(String)
  Element(Double, Int32)
}

///|
/// The boundary between two wrapped lines. `ix` is the byte offset just past
/// the last character of the line and `next_indent` is the continuation indent.
#derive(Eq)
pub(all) struct Boundary {
  ix : Int32
  next_indent : Int32
}

///|
/// How soft-wrapped continuation lines are indented.
#derive(Eq)
pub(all) enum IndentAdjustment {
  NoIndent
  SameIndent
  ExtraColumns(Int32)
}

///|
pub fn IndentAdjustment::default() -> IndentAdjustment {
  SameIndent
}

///|
/// A line wrapper driven by a caller-supplied character-width function.
pub struct LineWrapper {
  width_of : (Char) -> Double
}

///|
pub fn LineWrapper::with_char_width(width_of : (Char) -> Double) -> LineWrapper {
  { width_of, }
}

///|
fn max_indent() -> Int32 {
  256
}

///|
fn utf8_len(ch : Char) -> Int32 {
  let code = ch.to_int()
  if code < 0x80 {
    1
  } else if code < 0x800 {
    2
  } else if code < 0x10000 {
    3
  } else {
    4
  }
}

///|
fn is_closing_punctuation(code : Int32) -> Bool {
  code == 0x3001 ||
  code == 0x3002 ||
  code == 0x3009 ||
  code == 0x300B ||
  code == 0x300D ||
  code == 0x300F ||
  code == 0x3011 ||
  code == 0x3015 ||
  code == 0x3019 ||
  code == 0x301B ||
  code == 0xFF01 ||
  code == 0xFF09 ||
  code == 0xFF0C ||
  code == 0xFF0E ||
  code == 0xFF1F ||
  code == 0xFF3D ||
  code == 0xFF5D
}

///|
fn is_break_after(code : Int32) -> Bool {
  if code == 32 || code == 47 {
    true
  } else if code >= 0x3040 && code <= 0x30FF {
    true
  } else if code >= 0x3400 && code <= 0x9FFF {
    true
  } else if code >= 0xF900 && code <= 0xFAFF {
    true
  } else if code >= 0xFF01 && code <= 0xFF60 {
    true
  } else {
    false
  }
}

///|
priv struct WrapCandidate {
  offset : Int32
  char : Char?
  element_width : Double?
  starts_after_break : Bool
}

///|
fn candidates(fragments : Array[LineFragment]) -> Array[WrapCandidate] {
  let result : Array[WrapCandidate] = []
  let mut offset = 0
  let mut previous_break = true
  for fragment in fragments {
    match fragment {
      Text(text) =>
        for ch in text {
          let len = utf8_len(ch)
          result.push({
            offset,
            char: Some(ch),
            element_width: None,
            starts_after_break: previous_break &&
            !is_closing_punctuation(ch.to_int()),
          })
          previous_break = is_break_after(ch.to_int())
          offset = offset + len
        }
      Element(width, len_utf8) => {
        result.push({
          offset,
          char: None,
          element_width: Some(width),
          starts_after_break: previous_break,
        })
        previous_break = false
        offset = offset + len_utf8
      }
    }
  }
  result
}

///|
/// Wrap `fragments` at `wrap_width`, returning the line boundaries.
pub fn LineWrapper::wrap_line(
  self : LineWrapper,
  fragments : Array[LineFragment],
  wrap_width : Double,
  adjustment : IndentAdjustment,
) -> Array[Boundary] {
  let width_for_char = fn(ch : Char) -> Double { (self.width_of)(ch) }
  let all = candidates(fragments)
  let boundaries : Array[Boundary] = []
  let mut width = 0.0
  let mut first_non_whitespace_ix : Int32? = None
  let mut base_indent : Int32? = None
  let mut last_candidate_ix : Int32 = 0
  let mut last_candidate_width = 0.0
  let mut last_wrap_ix : Int32 = 0
  let mut grapheme_index : Int32 = 0
  let mut width_before_grapheme = 0.0
  for candidate in all {
    let ix = candidate.offset
    grapheme_index = ix
    width_before_grapheme = width
    if candidate.starts_after_break && first_non_whitespace_ix != None {
      last_candidate_ix = ix
      last_candidate_width = width
    }
    let item_width = match candidate.element_width {
      Some(element_width) => {
        if first_non_whitespace_ix == None {
          first_non_whitespace_ix = Some(ix)
        }
        element_width
      }
      None =>
        match candidate.char {
          Some(ch) => {
            if ch == '\n' {
              continue
            }
            if ch != ' ' && first_non_whitespace_ix == None {
              first_non_whitespace_ix = Some(ix)
            }
            width_for_char(ch)
          }
          None => 0.0
        }
    }
    width = width + item_width
    if width > wrap_width && grapheme_index > last_wrap_ix {
      let wrap_at_candidate = last_candidate_ix > last_wrap_ix &&
        width - last_candidate_width <= wrap_width
      let carried_width = if wrap_at_candidate {
        width - last_candidate_width
      } else {
        width - width_before_grapheme
      }
      if base_indent == None {
        match first_non_whitespace_ix {
          Some(first) => {
            let indent = first - last_wrap_ix
            base_indent = Some(
              if indent < max_indent() {
                indent
              } else {
                max_indent()
              },
            )
          }
          None => ()
        }
      }
      let next_indent = match adjustment {
        NoIndent => 0
        SameIndent =>
          match base_indent {
            Some(indent) => indent
            None => 0
          }
        ExtraColumns(extra) =>
          match base_indent {
            Some(indent) => {
              let candidate_indent = indent + extra
              let candidate_width = width_for_char(' ') *
                candidate_indent.to_double()
              let min_headroom = if carried_width > width_for_char(' ') * 2.0 {
                carried_width
              } else {
                width_for_char(' ') * 2.0
              }
              if candidate_width + min_headroom > wrap_width {
                0
              } else if candidate_indent < max_indent() {
                candidate_indent
              } else {
                max_indent()
              }
            }
            None => 0
          }
      }
      if wrap_at_candidate {
        last_wrap_ix = last_candidate_ix
        width = width - last_candidate_width
        width_before_grapheme = width_before_grapheme - last_candidate_width
      } else {
        last_wrap_ix = grapheme_index
        width = width - width_before_grapheme
        width_before_grapheme = 0.0
      }
      last_candidate_ix = 0
      let indent_width = width_for_char(' ') * next_indent.to_double()
      width = width + indent_width
      width_before_grapheme = width_before_grapheme + indent_width
      boundaries.push({ ix: last_wrap_ix, next_indent, })
    }
  }
  boundaries
}
