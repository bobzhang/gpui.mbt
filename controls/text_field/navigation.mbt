///|
fn field_selection_at(
  field : TextField,
  anchor : Int32,
  head : Int32,
  focused : Bool,
) -> Result[TextField, TextFieldError] {
  let selection = match @text.TextSelection::new(anchor, head) {
    Ok(value) => value
    Err(_) => return Err(InvalidSelection)
  }
  let document = match field.document.with_selection(selection) {
    Ok(value) => value
    Err(_) => return Err(InvalidSelection)
  }
  let measurement = if document == field.document {
    field.measurement
  } else {
    match rebase_field_measurement(field.measurement, document) {
      Ok(value) => value
      Err(error) => return Err(error)
    }
  }
  match
    validate_field_measurement(
      document,
      measurement,
      true,
      rect_height(field_content_bounds(field.bounds)),
    ) {
    Ok(_) => ()
    Err(error) => return Err(error)
  }
  let changed = match
    field_changed_selection({ ..field, measurement, }, document, focused) {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  field_close_history_group(changed)
}

///|
fn selection_left(
  field : TextField,
  shift : Bool,
) -> Result[TextField, TextFieldError] {
  let selection = field.document.selection()
  let stops = field_stops(field.measurement)
  let target = if !shift && !selection.is_collapsed() {
    selection.normalized_range().start()
  } else {
    previous_stop(stops, selection.head())
  }
  let anchor = if shift { selection.anchor() } else { target }
  field_selection_at(field, anchor, target, field.focused)
}

///|
fn selection_right(
  field : TextField,
  shift : Bool,
) -> Result[TextField, TextFieldError] {
  let selection = field.document.selection()
  let stops = field_stops(field.measurement)
  let target = if !shift && !selection.is_collapsed() {
    selection.normalized_range().end()
  } else {
    next_stop(stops, selection.head())
  }
  let anchor = if shift { selection.anchor() } else { target }
  field_selection_at(field, anchor, target, field.focused)
}

///|
fn selection_home(
  field : TextField,
  shift : Bool,
) -> Result[TextField, TextFieldError] {
  let target = field_stops(field.measurement)[0]
  let selection = field.document.selection()
  let anchor = if shift { selection.anchor() } else { target }
  field_selection_at(field, anchor, target, field.focused)
}

///|
fn selection_end(
  field : TextField,
  shift : Bool,
) -> Result[TextField, TextFieldError] {
  let stops = field_stops(field.measurement)
  let target = stops[stops.length() - 1]
  let selection = field.document.selection()
  let anchor = if shift { selection.anchor() } else { target }
  field_selection_at(field, anchor, target, field.focused)
}

///|
fn delete_field_selection(
  field : TextField,
  backward : Bool,
  measure : (@text.TextDocument) -> Result[
    @text_layout.TextMeasurement,
    TextFieldError,
  ],
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    TextFieldError,
  ],
) -> Result[TextField, TextFieldError] {
  let selection = field.document.selection()
  let range = if !selection.is_collapsed() {
    selection.normalized_range()
  } else {
    let stops = field_stops(field.measurement)
    let head = selection.head()
    let start = if backward { previous_stop(stops, head) } else { head }
    let end = if backward { head } else { next_stop(stops, head) }
    if start == end {
      return Ok(field)
    }
    @text.TextRange::new(start, end).unwrap()
  }
  let group_kind = if selection.is_collapsed() {
    if backward {
      Some(Backspace)
    } else {
      Some(ForwardDelete)
    }
  } else {
    None
  }
  prepare_field_replacement(field, range, "", group_kind, measure, admit)
}

///|
/// Bounded word-boundary rule for the single-line field. Whitespace, ASCII
/// punctuation, CJK punctuation and the katakana middle dot separate words;
/// every other scalar is a word character. This is deliberately not full
/// Unicode word segmentation, and targets snap to the measured cursor stops.
fn field_word_separator(c : Char) -> Bool {
  let scalar = c.to_int()
  c.is_whitespace() ||
  c.is_ascii_punctuation() ||
  (scalar >= 0x3000 && scalar <= 0x303F) ||
  scalar == 0x30FB
}

///|
fn last_stop_at_or_before(stops : Array[Int32], target : Int32) -> Int32 {
  let mut result = stops[0]
  for stop in stops {
    if stop > target {
      return result
    }
    result = stop
  }
  result
}

///|
/// UTF-16 offset of the start of the word before `offset`.
fn field_word_stop_left(text : String, offset : Int32) -> Int32 {
  let starts : Array[Int32] = []
  let ends : Array[Int32] = []
  let separators : Array[Bool] = []
  let mut position : Int32 = 0
  for c in text.iter() {
    starts.push(position)
    position += if c.to_int() > 0xFFFF { 2 } else { 1 }
    ends.push(position)
    separators.push(field_word_separator(c))
  }
  if starts.length() == 0 {
    return 0
  }
  let mut index = 0
  while index < ends.length() && ends[index] <= offset {
    index += 1
  }
  while index > 0 && separators[index - 1] {
    index -= 1
  }
  while index > 0 && !separators[index - 1] {
    index -= 1
  }
  if index >= starts.length() {
    position
  } else {
    starts[index]
  }
}

///|
/// UTF-16 offset of the end of the word after `offset`.
fn field_word_stop_right(text : String, offset : Int32) -> Int32 {
  let starts : Array[Int32] = []
  let separators : Array[Bool] = []
  let mut position : Int32 = 0
  for c in text.iter() {
    starts.push(position)
    position += if c.to_int() > 0xFFFF { 2 } else { 1 }
    separators.push(field_word_separator(c))
  }
  if starts.length() == 0 {
    return 0
  }
  let mut index = 0
  while index < starts.length() && starts[index] < offset {
    index += 1
  }
  while index < starts.length() && separators[index] {
    index += 1
  }
  while index < starts.length() && !separators[index] {
    index += 1
  }
  if index >= starts.length() {
    position
  } else {
    starts[index]
  }
}

///|
/// UTF-16 word range around `offset`, snapped to measured cursor stops. The
/// range is the word after leading separators; a position at the end of the
/// text selects the last word.
fn field_word_range_at(field : TextField, offset : Int32) -> (Int32, Int32) {
  let text = field.document.text()
  let stops = field_stops(field.measurement)
  let raw_end = field_word_stop_right(text, offset)
  let raw_start = field_word_stop_left(text, raw_end)
  let start = last_stop_at_or_before(stops, raw_start)
  let end = first_stop_at_or_after(stops, raw_end)
  (start, end)
}

///|
fn selection_word_left(
  field : TextField,
  shift : Bool,
) -> Result[TextField, TextFieldError] {
  let selection = field.document.selection()
  let stops = field_stops(field.measurement)
  let target = if !shift && !selection.is_collapsed() {
    selection.normalized_range().start()
  } else {
    last_stop_at_or_before(
      stops,
      field_word_stop_left(field.document.text(), selection.head()),
    )
  }
  let anchor = if shift { selection.anchor() } else { target }
  field_selection_at(field, anchor, target, field.focused)
}

///|
fn selection_word_right(
  field : TextField,
  shift : Bool,
) -> Result[TextField, TextFieldError] {
  let selection = field.document.selection()
  let stops = field_stops(field.measurement)
  let target = if !shift && !selection.is_collapsed() {
    selection.normalized_range().end()
  } else {
    first_stop_at_or_after(
      stops,
      field_word_stop_right(field.document.text(), selection.head()),
    )
  }
  let anchor = if shift { selection.anchor() } else { target }
  field_selection_at(field, anchor, target, field.focused)
}

///|
fn delete_word_field_selection(
  field : TextField,
  backward : Bool,
  measure : (@text.TextDocument) -> Result[
    @text_layout.TextMeasurement,
    TextFieldError,
  ],
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    TextFieldError,
  ],
) -> Result[TextField, TextFieldError] {
  let selection = field.document.selection()
  let range = if !selection.is_collapsed() {
    selection.normalized_range()
  } else {
    let stops = field_stops(field.measurement)
    let head = selection.head()
    let text = field.document.text()
    let target = if backward {
      last_stop_at_or_before(stops, field_word_stop_left(text, head))
    } else {
      first_stop_at_or_after(stops, field_word_stop_right(text, head))
    }
    let start = if backward { target } else { head }
    let end = if backward { head } else { target }
    if start == end {
      return Ok(field)
    }
    @text.TextRange::new(start, end).unwrap()
  }
  let group_kind = if selection.is_collapsed() {
    if backward {
      Some(Backspace)
    } else {
      Some(ForwardDelete)
    }
  } else {
    None
  }
  prepare_field_replacement(field, range, "", group_kind, measure, admit)
}

///|
fn is_field_shortcut(key : @primitives.Key, letter : String) -> Bool {
  match key {
    @primitives.Character(label) =>
      label == letter || label == letter.to_upper()
    _ => false
  }
}

///|
fn nearest_field_stop(field : TextField, layout_x : Double) -> Int32 {
  let stops = field_stops(field.measurement)
  let mut result = stops[0]
  let mut best_distance = 1.0e300
  for stop in stops {
    let caret = field.measurement.caret_at(stop).unwrap().strong()
    let x = caret.left()
    let distance = if x >= layout_x { x - layout_x } else { layout_x - x }
    if distance < best_distance {
      best_distance = distance
      result = stop
    }
  }
  result
}

///|
/// Resolve a pointer position to the nearest checked caret stop. The position
/// is clamped into the field's content box, so a drag that leaves the field
/// still tracks to the first or last stop.
fn field_head_at_position(
  field : TextField,
  position : @primitives.Point,
  hit_test : (@text.TextDocument, @primitives.Point) -> Result[
    @text_layout.TextHit,
    TextFieldError,
  ],
) -> Result[Int32, TextFieldError] {
  let content = field_content_bounds(field.bounds)
  let x = if position.x() < content.left() {
    content.left()
  } else if position.x() > content.right() {
    content.right()
  } else {
    position.x()
  }
  let y = if position.y() < content.top() {
    content.top()
  } else if position.y() > content.bottom() {
    content.bottom()
  } else {
    position.y()
  }
  let (text_origin, _) = field_run_geometry(field.measurement).unwrap()
  let hit_point = match
    @primitives.Point::new(
      x - content.left() + field.scroll_offset - text_origin.x(),
      y - content.top() - text_origin.y(),
    ) {
    Ok(value) => value
    Err(_) => return Err(InvalidHitResult)
  }
  let hit = match hit_test(field.document, hit_point) {
    Ok(value) => value
    Err(_) => return Err(HitTestFailed)
  }
  if hit.document() != field.document {
    return Err(InvalidHitResult)
  }
  let resolved = hit.resolved_utf16_offset()
  let mapped_caret = match field.measurement.caret_at(resolved) {
    Ok(value) => value
    Err(_) => return Err(InvalidHitResult)
  }
  if hit.resolved_is_cursor_position() != mapped_caret.is_cursor_position() {
    return Err(InvalidHitResult)
  }
  if hit.resolved_is_cursor_position() {
    Ok(resolved)
  } else {
    Ok(nearest_field_stop(field, hit_point.x()))
  }
}

///|
fn handle_field_click(
  field : TextField,
  position : @primitives.Point,
  modifiers : @primitives.Modifiers,
  hit_test : (@text.TextDocument, @primitives.Point) -> Result[
    @text_layout.TextHit,
    TextFieldError,
  ],
) -> Result[TextField, TextFieldError] {
  if !field.bounds.contains(position) {
    // A press outside the field cancels any drag. The revision advances so a
    // later hover cannot re-extend the stale anchor and a repaint is requested.
    if field.drag_anchor is Some(_) {
      let revision = match bump_field_revision(field.revision) {
        Ok(value) => value
        Err(error) => return Err(error)
      }
      return Ok({ ..field, drag_anchor: None, revision, })
    }
    return Ok(field)
  }
  let head = match field_head_at_position(field, position, hit_test) {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  let selection = field.document.selection()
  let anchor = if modifiers.shift() { selection.anchor() } else { head }
  field_selection_at(field, anchor, head, true)
}

///|
/// Extend an active drag selection to the pointer position. Movement without a
/// pressed primary button (a plain hover) has no anchor and changes nothing.
fn handle_field_drag(
  field : TextField,
  position : @primitives.Point,
  hit_test : (@text.TextDocument, @primitives.Point) -> Result[
    @text_layout.TextHit,
    TextFieldError,
  ],
) -> Result[TextField, TextFieldError] {
  let anchor = match field.drag_anchor {
    Some(value) => value
    None => return Ok(field)
  }
  if !field.focused {
    return Ok(field)
  }
  let head = match field_head_at_position(field, position, hit_test) {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  field_selection_at(field, anchor, head, true)
}

///|
