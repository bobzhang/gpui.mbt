///|
fn finite_field_metric(value : Double) -> Bool {
  !value.is_nan() && !value.is_inf()
}

///|
fn field_text_forbidden(text : String) -> Bool {
  for scalar in text.iter() {
    let value = scalar.to_int()
    if (value >= 0x0000 && value <= 0x001F) ||
      (value >= 0x007F && value <= 0x009F) ||
      value == 0x2028 ||
      value == 0x2029 {
      return true
    }
  }
  false
}

///|
fn validate_field_text(
  document : @text.TextDocument,
) -> Result[Unit, TextFieldError] {
  match document.utf8_length() {
    Ok(length) if length <= MAX_FIELD_UTF8_BYTES => ()
    _ => return Err(TextTooLarge)
  }
  if field_text_forbidden(document.text()) {
    Err(ForbiddenInput)
  } else {
    Ok(())
  }
}

///|
fn field_stops(measurement : @text_layout.TextMeasurement) -> Array[Int32] {
  let stops = []
  for caret in measurement.carets() {
    if caret.is_cursor_position() {
      stops.push(caret.utf16_offset())
    }
  }
  stops
}

///|
fn contains_stop(stops : Array[Int32], target : Int32) -> Bool {
  for stop in stops {
    if stop == target {
      return true
    }
  }
  false
}

///|
fn previous_stop(stops : Array[Int32], target : Int32) -> Int32 {
  let mut result = stops[0]
  for stop in stops {
    if stop >= target {
      return result
    }
    result = stop
  }
  result
}

///|
fn next_stop(stops : Array[Int32], target : Int32) -> Int32 {
  for stop in stops {
    if stop > target {
      return stop
    }
  }
  stops[stops.length() - 1]
}

///|
fn first_stop_at_or_after(stops : Array[Int32], target : Int32) -> Int32 {
  for stop in stops {
    if stop >= target {
      return stop
    }
  }
  stops[stops.length() - 1]
}

///|
fn rect_width(rect : @primitives.Rect) -> Double {
  rect.size().width()
}

///|
fn rect_height(rect : @primitives.Rect) -> Double {
  rect.size().height()
}

///|
/// Return the one checked layout-to-run mapping shared by validation, paint,
/// hit testing and scroll math. Coordinates are bounded before subtracting so
/// hostile but finite rectangles cannot overflow an intermediate extent.
fn field_run_geometry(
  measurement : @text_layout.TextMeasurement,
) -> Result[(@primitives.Point, @primitives.Rect), Unit] {
  let logical = measurement.logical_rect()
  let ink = measurement.ink_rect()
  let min_x = if logical.left() < 0.0 {
    if ink.left() < logical.left() {
      ink.left()
    } else {
      logical.left()
    }
  } else if ink.left() < 0.0 {
    ink.left()
  } else {
    0.0
  }
  let min_y = if logical.top() < 0.0 {
    if ink.top() < logical.top() {
      ink.top()
    } else {
      logical.top()
    }
  } else if ink.top() < 0.0 {
    ink.top()
  } else {
    0.0
  }
  let max_x = if logical.right() > ink.right() {
    logical.right()
  } else {
    ink.right()
  }
  let max_y = if logical.bottom() > ink.bottom() {
    logical.bottom()
  } else {
    ink.bottom()
  }
  for caret in measurement.carets() {
    if caret.is_cursor_position() {
      let strong = caret.strong()
      // Only ink may expand the logical line's coverage union. Cursor-stop
      // geometry outside that line is unsupported, even when a large ink
      // rectangle would otherwise contain it.
      if strong.left() < logical.left() ||
        strong.right() > logical.right() ||
        strong.top() < logical.top() ||
        strong.bottom() > logical.bottom() {
        return Err(())
      }
    }
  }
  // Round outward to full logical pixels. Pango ink such as -1.7 needs a
  // two-pixel inset so the rasterized negative-bearing pixel remains inside
  // the viewport even when the measured edge is fractional.
  let rounded_min_x = min_x.floor()
  let rounded_max_x = max_x.ceil()
  let rounded_min_y = min_y.floor()
  let rounded_max_y = max_y.ceil()
  // Check endpoints before subtracting. The union has an origin no less than
  // zero after inset, and these coordinate limits bound every intermediate.
  if rounded_min_x < 0.0 - MAX_FIELD_WIDTH ||
    rounded_max_x > MAX_FIELD_WIDTH ||
    rounded_min_y < 0.0 - MAX_FIELD_HEIGHT ||
    rounded_max_y > MAX_FIELD_HEIGHT {
    return Err(())
  }
  let width = rounded_max_x - rounded_min_x
  let height = rounded_max_y - rounded_min_y
  if !finite_field_metric(width) ||
    !finite_field_metric(height) ||
    width > MAX_FIELD_WIDTH ||
    height > MAX_FIELD_HEIGHT {
    return Err(())
  }
  let paint_width = if width < 1.0 { 1.0 } else { width }
  let paint_height = if height < 1.0 { 1.0 } else { height }
  match
    (
      @primitives.Point::new(0.0 - rounded_min_x, 0.0 - rounded_min_y),
      @primitives.Rect::new(0.0, 0.0, paint_width, paint_height),
    ) {
    (Ok(origin), Ok(bounds)) => Ok((origin, bounds))
    _ => Err(())
  }
}

///|
fn validate_field_measurement(
  document : @text.TextDocument,
  measurement : @text_layout.TextMeasurement,
  validate_selection : Bool,
  content_height : Double,
) -> Result[Unit, TextFieldError] {
  if measurement.document() != document ||
    measurement.line_count() != 1 ||
    measurement.unknown_glyph_count() != 0 {
    return Err(UnsupportedLayout)
  }
  let logical = measurement.logical_rect()
  let ink = measurement.ink_rect()
  let (_, run_bounds) = match field_run_geometry(measurement) {
    Ok(value) => value
    Err(_) => return Err(UnsupportedLayout)
  }
  if rect_width(logical) > MAX_FIELD_WIDTH ||
    rect_height(logical) > MAX_FIELD_HEIGHT ||
    rect_width(ink) > MAX_FIELD_WIDTH ||
    rect_height(ink) > MAX_FIELD_HEIGHT ||
    rect_height(run_bounds) > content_height ||
    measurement.first_line_baseline() > MAX_FIELD_HEIGHT ||
    measurement.first_line_baseline() > logical.bottom() {
    return Err(UnsupportedLayout)
  }
  let carets = measurement.carets()
  let stops = []
  let mut previous_x : Double? = None
  for caret in carets {
    if caret.is_cursor_position() {
      let strong = caret.strong()
      let weak = caret.weak()
      if strong != weak ||
        strong.left() < logical.left() ||
        strong.right() > logical.right() ||
        strong.top() < logical.top() ||
        strong.bottom() > logical.bottom() ||
        rect_height(strong) <= 0.0 {
        return Err(UnsupportedLayout)
      }
      match previous_x {
        Some(x) if strong.left() < x => return Err(UnsupportedLayout)
        _ => ()
      }
      previous_x = Some(strong.left())
      stops.push(caret.utf16_offset())
    }
  }
  if stops.length() == 0 ||
    stops[0] != 0 ||
    stops[stops.length() - 1] != document.utf16_length() {
    return Err(UnsupportedLayout)
  }
  if !validate_selection {
    return Ok(())
  }
  let selection = document.selection()
  if !contains_stop(stops, selection.anchor()) ||
    !contains_stop(stops, selection.head()) {
    return Err(InvalidSelection)
  }
  Ok(())
}

///|
fn rebase_field_measurement(
  source : @text_layout.TextMeasurement,
  document : @text.TextDocument,
) -> Result[@text_layout.TextMeasurement, TextFieldError] {
  match
    @text_layout.TextMeasurement::new(
      document,
      source.logical_rect(),
      source.ink_rect(),
      source.first_line_baseline(),
      source.line_count(),
      source.unknown_glyph_count(),
      source.carets(),
    ) {
    Ok(measurement) => Ok(measurement)
    Err(_) => Err(UnsupportedLayout)
  }
}

///|
fn field_content_bounds(bounds : @primitives.Rect) -> @primitives.Rect {
  let width = rect_width(bounds)
  let height = rect_height(bounds)
  let inset_x = if width < FIELD_PADDING * 2.0 {
    width / 2.0
  } else {
    FIELD_PADDING
  }
  let inset_y = if height < FIELD_PADDING * 2.0 {
    height / 2.0
  } else {
    FIELD_PADDING
  }
  @primitives.Rect::new(
    bounds.left() + inset_x,
    bounds.top() + inset_y,
    width - inset_x * 2.0,
    height - inset_y * 2.0,
  ).unwrap()
}

///|
fn max_field_extent(field : TextField) -> Double {
  let (_, bounds) = field_run_geometry(field.measurement).unwrap()
  rect_width(bounds)
}

///|
fn clamp_field_scroll(field : TextField, value : Double) -> Double {
  let viewport_width = rect_width(field_content_bounds(field.bounds))
  let usable_width = if viewport_width > 1.0 {
    viewport_width - 1.0
  } else {
    0.0
  }
  let maximum = max_field_extent(field) - usable_width
  let max_scroll = if maximum > 0.0 { maximum } else { 0.0 }
  if value < 0.0 {
    0.0
  } else if value > max_scroll {
    max_scroll
  } else {
    value
  }
}

///|
fn field_scroll_for_head(field : TextField, head : Int32) -> Double {
  let caret = match field.measurement.caret_at(head) {
    Ok(value) => value
    Err(_) => return field.scroll_offset
  }
  let (text_origin, _) = field_run_geometry(field.measurement).unwrap()
  let x = text_origin.x() + caret.strong().left()
  let viewport_width = rect_width(field_content_bounds(field.bounds))
  let usable_width = if viewport_width > 1.0 {
    viewport_width - 1.0
  } else {
    0.0
  }
  let mut offset = field.scroll_offset
  if x < offset {
    offset = x
  } else if x > offset + usable_width {
    offset = x - usable_width
  }
  clamp_field_scroll(field, offset)
}
