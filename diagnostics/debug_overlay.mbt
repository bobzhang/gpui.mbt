///|
/// Frame-time overlay modes.
#derive(Eq)
pub(all) enum DebugOverlayMode {
  Hidden
  Minimal
  Full
}

///|
pub const MAX_OVERLAY_SAMPLES : Int32 = 1000

///|
/// A developer readout of recent frame durations.
pub struct DebugFrameOverlay {
  mode : Ref[DebugOverlayMode]
  durations : Array[Double]
  total_frame_count : Ref[Int64]
}

///|
pub fn DebugFrameOverlay::new() -> DebugFrameOverlay {
  { mode: Ref(Hidden), durations: [], total_frame_count: Ref(0L), }
}

///|
pub fn DebugFrameOverlay::mode(self : DebugFrameOverlay) -> DebugOverlayMode {
  self.mode.val
}

///|
pub fn DebugFrameOverlay::set_mode(
  self : DebugFrameOverlay,
  mode : DebugOverlayMode,
) -> Unit {
  self.mode.val = mode
}

///|
pub fn DebugFrameOverlay::is_enabled(self : DebugFrameOverlay) -> Bool {
  self.mode.val != Hidden
}

///|
pub fn DebugFrameOverlay::reset_stats(self : DebugFrameOverlay) -> Unit {
  self.durations.clear()
}

///|
pub fn DebugFrameOverlay::record_frame(
  self : DebugFrameOverlay,
  milliseconds : Double,
) -> Unit {
  self.total_frame_count.val = self.total_frame_count.val + 1L
  if self.durations.length() >= MAX_OVERLAY_SAMPLES {
    ignore(self.durations.pop())
  }
  self.durations.push(milliseconds)
}

///|
fn format_overlay_ms(value : Double?) -> String {
  match value {
    None => "   -- MS"
    Some(milliseconds) => {
      let rounded = (milliseconds * 10.0).round() / 10.0
      let text = rounded.to_string()
      let mut body = text
      if !body.contains(".") {
        body = body + ".0"
      }
      let padding = if body.length() >= 5 { 0 } else { 5 - body.length() }
      let spaces = " ".repeat(padding)
      spaces + body + " MS"
    }
  }
}

///|
fn percentile(samples : Array[Double], numerator : Int32) -> Double? {
  if samples.length() == 0 {
    return None
  }
  Some(samples[(samples.length() - 1) * numerator / 100])
}

///|
pub fn DebugFrameOverlay::lines(self : DebugFrameOverlay) -> Array[String] {
  if self.mode.val == Hidden {
    return []
  }
  let current = if self.durations.length() == 0 {
    None
  } else {
    Some(self.durations[self.durations.length() - 1])
  }
  if self.mode.val == Minimal {
    return [format_overlay_ms(current)]
  }
  let sorted = self.durations.copy()
  sorted.sort()
  let frame_count = if self.total_frame_count.val > 99999L {
    "LOTS"
  } else {
    self.total_frame_count.val.to_string()
  }
  let padding = if frame_count.length() >= 5 {
    0
  } else {
    5 - frame_count.length()
  }
  let padded_count = " ".repeat(padding) + frame_count
  [
    "CUR " + format_overlay_ms(current),
    "1%  " + format_overlay_ms(percentile(sorted, 99)),
    "10% " + format_overlay_ms(percentile(sorted, 90)),
    "MAX " +
    format_overlay_ms(
      if sorted.length() == 0 {
        None
      } else {
        Some(sorted[sorted.length() - 1])
      },
    ),
    "FRAMES " + padded_count,
  ]
}

///|
pub fn DebugFrameOverlay::total_frame_count(self : DebugFrameOverlay) -> Int64 {
  self.total_frame_count.val
}

///|
pub fn DebugFrameOverlay::set_total_frame_count(
  self : DebugFrameOverlay,
  count : Int64,
) -> Unit {
  self.total_frame_count.val = count
}

///|
/// Characters with a bitmap glyph in the overlay font.
pub fn overlay_glyph_available(character : Char) -> Bool {
  let code = character.to_int()
  (code >= 48 && code <= 57) ||
  code == 32 ||
  code == 37 ||
  code == 45 ||
  code == 46 ||
  (code >= 65 && code <= 90)
}
