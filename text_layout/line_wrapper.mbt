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
  ExtraColumns(Int64)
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
fn first_code(text : String, offset : Int32, len : Int32) -> Int32 {
  for ch in byte_slice(text, offset, offset + len) {
    return ch.to_int()
  }
  return 0
}

///|
fn utf16_units(ch : Char) -> Int32 {
  if ch.is_bmp() {
    1
  } else {
    2
  }
}

///|
/// Slice by UTF-8 byte boundaries. MoonBit string indexing uses UTF-16 code
/// units, so byte offsets recorded by the upstream API must be translated.
fn byte_slice(text : String, start_byte : Int32, end_byte : Int32) -> String {
  let total = byte_length(text)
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
    byte_offset = byte_offset + utf8_len(ch)
    end_unit = end_unit + utf16_units(ch)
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
/// Round a double to the nearest f32 value. Upstream widths are `f32` pixels;
/// wrapping decisions compare accumulated f32 widths, so the port must use the
/// same precision to keep exact-boundary cases stable.
fn f32(value : Double) -> Double {
  let bits = value.reinterpret_as_int64()
  let sign = bits & (1L << 63)
  let exponent = (bits >> 52) & 0x7FFL
  let fraction = bits & ((1L << 52) - 1L)
  if exponent == 0L || exponent == 0x7FFL {
    return value
  }
  let mantissa = fraction | (1L << 52)
  let shift = 29
  let remainder = mantissa & ((1L << shift) - 1L)
  let mut base = mantissa >> shift
  let halfway = 1L << (shift - 1)
  if remainder > halfway || (remainder == halfway && (base & 1L) == 1L) {
    base = base + 1L
  }
  let mut exponent = exponent
  if base == 1L << 24 {
    base = 1L << 23
    exponent = exponent + 1L
  }
  let rounded = sign | (exponent << 52) | ((base - (1L << 23)) << shift)
  rounded.reinterpret_as_double()
}

///|
fn byte_length(text : String) -> Int32 {
  let mut length = 0
  for ch in text {
    length = length + utf8_len(ch)
  }
  length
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
  is_grapheme_boundary : Bool
}

///|
fn candidates(fragments : Array[LineFragment]) -> Array[WrapCandidate] {
  let result : Array[WrapCandidate] = []
  let mut offset = 0
  let mut previous_break = true
  let cluster_starts : Map[Int32, Unit] = Map([])
  for
    (cluster_offset, _) in graphemes(
      fragments.fold(init="", fn(acc, fragment) {
        match fragment {
          Text(text) => acc + text
          Element(_, len_utf8) => acc + "a".repeat(len_utf8)
        }
      }),
    ) {
    cluster_starts[cluster_offset] = ()
  }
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
            is_grapheme_boundary: cluster_starts.contains(offset),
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
          is_grapheme_boundary: cluster_starts.contains(offset),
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
  let width_for_char = fn(ch : Char) -> Double { f32((self.width_of)(ch)) }
  let wrap_width = f32(wrap_width)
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
    if candidate.is_grapheme_boundary {
      grapheme_index = ix
      width_before_grapheme = width
    }
    if candidate.starts_after_break &&
      candidate.is_grapheme_boundary &&
      first_non_whitespace_ix != None {
      last_candidate_ix = ix
      last_candidate_width = width
    }
    let item_width = match candidate.element_width {
      Some(element_width) => {
        if first_non_whitespace_ix == None {
          first_non_whitespace_ix = Some(ix)
        }
        f32(element_width)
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
    width = f32(width + item_width)
    if width > wrap_width && grapheme_index > last_wrap_ix {
      let wrap_at_candidate = last_candidate_ix > last_wrap_ix &&
        f32(width - last_candidate_width) <= wrap_width
      let carried_width = if wrap_at_candidate {
        f32(width - last_candidate_width)
      } else {
        f32(width - width_before_grapheme)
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
              let candidate_indent = indent.to_int64() + extra
              let candidate_width = width_for_char(' ') *
                candidate_indent.to_double()
              let min_headroom = if carried_width > width_for_char(' ') * 2.0 {
                carried_width
              } else {
                width_for_char(' ') * 2.0
              }
              if f32(candidate_width + min_headroom) > wrap_width {
                0
              } else if candidate_indent < max_indent().to_int64() {
                candidate_indent.to_int()
              } else {
                max_indent()
              }
            }
            None => 0
          }
      }
      if wrap_at_candidate {
        last_wrap_ix = last_candidate_ix
        width = f32(width - last_candidate_width)
        width_before_grapheme = f32(
          width_before_grapheme - last_candidate_width,
        )
      } else {
        last_wrap_ix = grapheme_index
        width = f32(width - width_before_grapheme)
        width_before_grapheme = 0.0
      }
      last_candidate_ix = 0
      let indent_width = f32(width_for_char(' ') * next_indent.to_double())
      width = f32(width + indent_width)
      width_before_grapheme = f32(width_before_grapheme + indent_width)
      boundaries.push({ ix: last_wrap_ix, next_indent, })
    }
  }
  boundaries
}

///|
/// The direction a truncated line keeps.
#derive(Eq)
pub(all) enum TruncateFrom {
  Start
  End
  Middle
}

///|
/// A styled run of bytes in a line.
#derive(Eq)
pub(all) struct TextRun {
  len : Int32
  style : Int32
}

///|
pub fn TextRun::new(len : Int32, style : Int32) -> TextRun {
  { len, style, }
}

///|
fn is_combining(code : Int32) -> Bool {
  (code >= 0x0300 && code <= 0x036F) ||
  (code >= 0x0483 && code <= 0x0489) ||
  (code >= 0x0591 && code <= 0x05BD) ||
  (code >= 0x0610 && code <= 0x061A) ||
  (code >= 0x064B && code <= 0x065F) ||
  (code >= 0x0670 && code == 0x0670) ||
  (code >= 0x06D6 && code <= 0x06DC) ||
  (code >= 0x0900 && code <= 0x0903) ||
  (code >= 0x093A && code <= 0x094F) ||
  (code >= 0x0951 && code <= 0x0957) ||
  (code >= 0x0962 && code <= 0x0963) ||
  (code >= 0x1AB0 && code <= 0x1AFF) ||
  (code >= 0x1DC0 && code <= 0x1DFF) ||
  (code >= 0x20D0 && code <= 0x20FF) ||
  (code >= 0x302A && code <= 0x302F) ||
  (code >= 0x3099 && code <= 0x309A) ||
  (code >= 0xFE20 && code <= 0xFE2F)
}

///|
fn is_grapheme_extend(code : Int32) -> Bool {
  is_combining(code) ||
  (code >= 0xFE00 && code <= 0xFE0F) ||
  (code >= 0xE0100 && code <= 0xE01EF) ||
  (code >= 0x1F3FB && code <= 0x1F3FF)
}

///|
fn is_prepend(code : Int32) -> Bool {
  (code >= 0x0600 && code <= 0x0605) ||
  code == 0x06DD ||
  code == 0x070F ||
  code == 0x08E2 ||
  code == 0x110BD ||
  code == 0x110CD
}

///|
fn is_regional_indicator(code : Int32) -> Bool {
  code >= 0x1F1E6 && code <= 0x1F1FF
}

///|
/// Grapheme cluster boundaries for the scripts exercised by the upstream
/// wrapper tests: base characters with combining marks and emoji modifiers,
/// ZWJ sequences, regional-indicator pairs, and CRLF.
fn graphemes(text : String) -> Array[(Int32, Int32)] {
  let chars : Array[(Int32, Int32, Int32)] = []
  let mut offset = 0
  for ch in text {
    let len = utf8_len(ch)
    chars.push((offset, len, ch.to_int()))
    offset = offset + len
  }
  let result : Array[(Int32, Int32)] = []
  let mut index = 0
  while index < chars.length() {
    let (start_offset, _, start_code) = chars[index]
    let mut end = index + 1
    let mut end_offset = start_offset + chars[index].1
    let mut regional_count = if is_regional_indicator(start_code) {
      1
    } else {
      0
    }
    while end < chars.length() {
      let next_code = chars[end].2
      let previous_code = chars[end - 1].2
      if previous_code == 0x0D && next_code == 0x0A {
        end_offset = chars[end].0 + chars[end].1
        end = end + 1
        continue
      }
      if is_grapheme_extend(next_code) {
        end_offset = chars[end].0 + chars[end].1
        end = end + 1
        continue
      }
      if previous_code == 0x200D {
        end_offset = chars[end].0 + chars[end].1
        end = end + 1
        continue
      }
      if next_code == 0x200D {
        end_offset = chars[end].0 + chars[end].1
        end = end + 1
        continue
      }
      if is_prepend(start_code) && end == index + 1 {
        end_offset = chars[end].0 + chars[end].1
        end = end + 1
        continue
      }
      if is_regional_indicator(next_code) && regional_count == 1 {
        end_offset = chars[end].0 + chars[end].1
        regional_count = 2
        end = end + 1
        continue
      }
      break
    }
    result.push((start_offset, end_offset - start_offset))
    index = end
  }
  result
}

///|
fn trim_truncation_end(text : String) -> String {
  let all = graphemes(text)
  let mut end = 0
  for i = all.length() - 1; i >= 0; i = i - 1 {
    let (offset, len) = all[i]
    let grapheme = byte_slice(text, offset, offset + len)
    let mut printable = false
    for ch in grapheme {
      if !(ch == ' ' ||
        ch == '\t' ||
        ch == '\n' ||
        ch == '\r' ||
        ch == ',' ||
        ch == '.' ||
        ch == '!' ||
        ch == '?' ||
        ch == ';' ||
        ch == ':' ||
        ch == '-' ||
        ch == '_' ||
        ch == '(' ||
        ch == ')' ||
        ch == '[' ||
        ch == ']' ||
        ch == '{' ||
        ch == '}' ||
        ch == '\'' ||
        ch == '"' ||
        ch == '/' ||
        ch == '\\' ||
        ch == '@' ||
        ch == '#' ||
        ch == '$' ||
        ch == '%' ||
        ch == '^' ||
        ch == '&' ||
        ch == '*' ||
        ch == '+' ||
        ch == '=' ||
        ch == '~' ||
        ch == '`' ||
        ch == '|' ||
        ch == '<' ||
        ch == '>' ||
        ch == '…' ||
        ch == '\u{00a0}') {
        printable = true
      }
    }
    if printable {
      end = offset + len
      break
    }
  }
  byte_slice(text, 0, end)
}

///|
fn width_for_grapheme(
  width_of : (Char) -> Double,
  text : String,
  offset : Int32,
  len : Int32,
) -> Double {
  let mut width = 0.0
  for ch in byte_slice(text, offset, offset + len) {
    width = f32(width + width_of(ch))
  }
  width
}

///|
/// The byte range to remove for truncation, or `None` when the line fits.
pub fn LineWrapper::truncation_range(
  self : LineWrapper,
  line : String,
  truncate_width : Double,
  truncation_affix : String,
  from : TruncateFrom,
) -> (Int32, Int32)? {
  let width_of = self.width_of
  let all = graphemes(line)
  let mut width = 0.0
  let mut suffix_width = 0.0
  for ch in truncation_affix {
    suffix_width = f32(suffix_width + width_of(ch))
  }
  let mut truncate_ix = 0
  match from {
    Start => {
      truncate_ix = byte_length(line)
      for i = all.length() - 1; i >= 0; i = i - 1 {
        let (offset, len) = all[i]
        if f32(width + suffix_width) < truncate_width {
          truncate_ix = offset + len
        }
        width = width + width_for_grapheme(width_of, line, offset, len)
        if width.floor() > truncate_width {
          return Some((0, truncate_ix))
        }
      }
    }
    End =>
      for (offset, len) in all {
        if f32(width + suffix_width) < truncate_width {
          truncate_ix = offset
        }
        width = f32(width + width_for_grapheme(width_of, line, offset, len))
        if width.floor() > truncate_width {
          let trimmed = trim_truncation_end(byte_slice(line, 0, truncate_ix))
          return Some((byte_length(trimmed), byte_length(line)))
        }
      }
    Middle => {
      let mut total_width = 0.0
      for ch in line {
        total_width = f32(total_width + width_of(ch))
      }
      if total_width <= truncate_width {
        return None
      }
      let content_budget = f32(truncate_width - suffix_width)
      if content_budget <= 0.0 {
        return Some((0, byte_length(line)))
      }
      let front_budget = f32(content_budget * (2.0 / 3.0))
      let back_budget = f32(content_budget - front_budget)
      let mut front_width = 0.0
      let mut front_end_ix = 0
      for (offset, len) in all {
        let grapheme_width = width_for_grapheme(width_of, line, offset, len)
        if f32(front_width + grapheme_width) > front_budget {
          break
        }
        front_width = f32(front_width + grapheme_width)
        front_end_ix = offset + len
      }
      let mut back_width = 0.0
      let mut back_start_ix = byte_length(line)
      for i = all.length() - 1; i >= 0; i = i - 1 {
        let (offset, len) = all[i]
        let grapheme_width = width_for_grapheme(width_of, line, offset, len)
        if f32(back_width + grapheme_width) > back_budget {
          break
        }
        back_width = f32(back_width + grapheme_width)
        back_start_ix = offset
      }
      if front_end_ix >= back_start_ix {
        return Some((0, byte_length(line)))
      }
      return Some((front_end_ix, back_start_ix))
    }
  }
  None
}

///|

///|
/// Split styled runs for a removed byte range, keeping the affix on the run
/// adjacent to the cut.
pub fn truncate_runs(
  runs : Array[TextRun],
  removed_start : Int32,
  removed_end : Int32,
  affix : String,
  from : TruncateFrom,
) -> Array[TextRun] {
  let affix_index = match from {
    Start => if removed_end - 1 > 0 { removed_end - 1 } else { 0 }
    End | Middle => removed_start
  }
  let result : Array[TextRun] = []
  let mut run_start = 0
  for run in runs {
    let run_end = run_start + run.len
    let mut prefix_len = if removed_start - run_start > 0 {
      let candidate = removed_start - run_start
      if candidate < run.len {
        candidate
      } else {
        run.len
      }
    } else {
      0
    }
    let mut suffix_len = if run_end - removed_end > 0 {
      let candidate = run_end - removed_end
      if candidate < run.len {
        candidate
      } else {
        run.len
      }
    } else {
      0
    }
    if run_start <= affix_index && affix_index < run_end {
      if from == Start {
        suffix_len = suffix_len + byte_length(affix)
      } else {
        prefix_len = prefix_len + byte_length(affix)
      }
    }
    for len in [prefix_len, suffix_len] {
      if len > 0 {
        result.push({ len, style: run.style, })
      }
    }
    run_start = run_end
  }
  result
}

///|
/// Truncate one line to a width, returning the text and adjusted runs.
pub fn LineWrapper::truncate_line(
  self : LineWrapper,
  line : String,
  truncate_width : Double,
  truncation_affix : String,
  runs : Array[TextRun],
  from : TruncateFrom,
) -> (String, Array[TextRun]) {
  match self.truncation_range(line, truncate_width, truncation_affix, from) {
    Some((start, end)) => {
      let result = byte_slice(line, 0, start) +
        truncation_affix +
        byte_slice(line, end, byte_length(line))
      let adjusted = truncate_runs(runs, start, end, truncation_affix, from)
      (result, adjusted)
    }
    None => (line, runs)
  }
}

///|
/// Truncate text to fit within `max_lines` wrapped lines.
pub fn LineWrapper::truncate_wrapped_line(
  self : LineWrapper,
  text : String,
  wrap_width : Double,
  max_lines : Int32,
  truncation_affix : String,
  runs : Array[TextRun],
  from : TruncateFrom,
) -> (String, Array[TextRun]) {
  if max_lines <= 1 || from == Start {
    return self.truncate_line(
      text,
      wrap_width * max_lines.to_double(),
      truncation_affix,
      runs,
      from,
    )
  }
  if from == Middle {
    return self.truncate_line(text, wrap_width, truncation_affix, runs, from)
  }
  let width_of = self.width_of
  let space_width = width_of(' ')
  let mut affix_width = 0.0
  for ch in truncation_affix {
    affix_width = f32(affix_width + width_of(ch))
  }
  let all = graphemes(text)
  let mut width = 0.0
  let mut line = 0
  let mut first_non_whitespace_ix : Int32? = None
  let mut last_candidate_ix : Int32 = 0
  let mut last_candidate_width = 0.0
  let mut last_wrap_ix : Int32 = 0
  let mut indent : Int32? = None
  let mut truncate_ix : Int32 = 0
  let mut previous_break = true
  for (offset, len) in all {
    let code = first_code(text, offset, len)
    let is_break = previous_break && !is_closing_punctuation(code)
    previous_break = is_break_after(code)
    if code == 10 || (code == 13 && len == 2) {
      if line >= max_lines - 1 &&
        !byte_slice(text, offset + len, byte_length(text)).trim().is_empty() {
        let truncated = trim_truncation_end(byte_slice(text, 0, truncate_ix))
        let result = truncated + truncation_affix
        let adjusted = truncate_runs(
          runs,
          byte_length(truncated),
          byte_length(text),
          truncation_affix,
          End,
        )
        return (result, adjusted)
      }
      line = line + 1
      width = 0.0
      first_non_whitespace_ix = None
      last_candidate_ix = 0
      last_candidate_width = 0.0
      last_wrap_ix = offset + len
      indent = None
      truncate_ix = offset + len
      continue
    }
    let grapheme_width = width_for_grapheme(width_of, text, offset, len)
    if is_break && first_non_whitespace_ix != None {
      last_candidate_ix = offset
      last_candidate_width = width
    }
    if code != 32 && first_non_whitespace_ix == None {
      first_non_whitespace_ix = Some(offset)
    }
    width = width + grapheme_width
    if line < max_lines - 1 {
      if width > wrap_width && offset > last_wrap_ix {
        match (indent, first_non_whitespace_ix) {
          (None, Some(first_nw)) => {
            let candidate = first_nw - last_wrap_ix
            indent = Some(
              if candidate < max_indent() {
                candidate
              } else {
                max_indent()
              },
            )
          }
          _ => ()
        }
        if last_candidate_ix > last_wrap_ix &&
          f32(width - last_candidate_width) <= wrap_width {
          last_wrap_ix = last_candidate_ix
          width = f32(width - last_candidate_width)
        } else {
          last_wrap_ix = offset
          width = grapheme_width
        }
        last_candidate_ix = 0
        match indent {
          Some(ind) => width = f32(width + f32(space_width * ind.to_double()))
          None => ()
        }
        line = line + 1
        truncate_ix = last_wrap_ix
        if line == max_lines - 1 {
          let mut prefix_width = space_width *
            (match indent {
              Some(ind) => ind.to_double()
              None => 0.0
            })
          for
            (carried_offset, carried_len) in graphemes(
              text[last_wrap_ix:offset + len].to_owned(),
            ) {
            let absolute = last_wrap_ix + carried_offset
            let carried_width = width_for_grapheme(
              width_of, text, absolute, carried_len,
            )
            prefix_width = f32(prefix_width + carried_width)
            if f32(prefix_width + affix_width) > wrap_width {
              break
            }
            truncate_ix = absolute + carried_len
          }
        }
      }
    } else if width + affix_width <= wrap_width {
      truncate_ix = offset + len
    }
    if line >= max_lines - 1 && width > wrap_width {
      let truncated = trim_truncation_end(byte_slice(text, 0, truncate_ix))
      let result = truncated + truncation_affix
      let adjusted = truncate_runs(
        runs,
        byte_length(truncated),
        byte_length(text),
        truncation_affix,
        End,
      )
      return (result, adjusted)
    }
  }
  (text, runs)
}
