///|
/// A window decoration button.
#derive(Eq)
pub(all) enum WindowButton {
  Minimize
  Maximize
  Close
}

///|
/// The stable identifier used by element APIs.
pub fn WindowButton::id(self : WindowButton) -> String {
  match self {
    Minimize => "minimize"
    Maximize => "maximize"
    Close => "close"
  }
}

///|
pub let max_buttons_per_side : Int32 = 3

///|
/// A malformed desktop button layout string.
#derive(Eq)
pub(all) enum WindowButtonLayoutError {
  NoValidButtons
}

///|
/// Which decoration buttons appear on each side of a titlebar.
pub(all) struct WindowButtonLayout {
  left : Array[WindowButton?]
  right : Array[WindowButton?]
}

///|
fn empty_side() -> Array[WindowButton?] {
  let side : Array[WindowButton?] = []
  for _ in 0..<max_buttons_per_side {
    side.push(None)
  }
  side
}

///|
/// The built-in fallback layout used when the desktop reports nothing.
pub fn WindowButtonLayout::linux_default() -> WindowButtonLayout {
  { left: empty_side(), right: [Some(Minimize), Some(Maximize), Some(Close)], }
}

///|
fn button_from_name(name : String) -> WindowButton? {
  if name == "minimize" {
    Some(Minimize)
  } else if name == "maximize" {
    Some(Maximize)
  } else if name == "close" {
    Some(Close)
  } else {
    None
  }
}

///|
fn button_index(button : WindowButton) -> Int32 {
  match button {
    Minimize => 0
    Maximize => 1
    Close => 2
  }
}

///|
/// Parse a GNOME-style `button-layout` string such as
/// `"close,minimize:maximize"`. Unknown names are collected; if no valid
/// button remains anywhere the string is rejected.
pub fn WindowButtonLayout::parse(
  layout_string : String,
) -> Result[WindowButtonLayout, WindowButtonLayoutError] {
  let colon = layout_string.find(":")
  let left_text = match colon {
    Some(index) => layout_string.exact_view(start=0, end=index).to_owned()
    None => ""
  }
  let right_text = match colon {
    Some(index) =>
      layout_string
      .exact_view(start=index + 1, end=layout_string.length())
      .to_owned()
    None => layout_string
  }
  let seen : Array[Bool] = [false, false, false]
  let mut unrecognized = false
  let parse_side = fn(text : String) -> Array[WindowButton?] {
    let result = empty_side()
    let mut slot = 0
    for raw in text.split(",").to_array() {
      let name = raw.trim().to_owned()
      if name == "" {
        continue
      }
      match button_from_name(name) {
        None => unrecognized = true
        Some(button) => {
          let index = button_index(button)
          if seen[index] {
            continue
          }
          if slot < max_buttons_per_side {
            result[slot] = Some(button)
            seen[index] = true
            slot = slot + 1
          }
        }
      }
    }
    result
  }
  let left = parse_side(left_text)
  let right = parse_side(right_text)
  let has_any = left.any(fn(button) { button != None }) ||
    right.any(fn(button) { button != None })
  if unrecognized && !has_any {
    Err(NoValidButtons)
  } else {
    Ok({ left, right, })
  }
}

///|
fn format_side(side : Array[WindowButton?]) -> String {
  let mut text = ""
  for button in side {
    match button {
      Some(button) => {
        if text != "" {
          text = text + ","
        }
        text = text + button.id()
      }
      None => ()
    }
  }
  text
}

///|
/// Canonical GNOME-style form of this layout.
pub fn WindowButtonLayout::format(self : WindowButtonLayout) -> String {
  format_side(self.left) + ":" + format_side(self.right)
}

///|
/// Nanoseconds between refreshes for a refresh rate in hertz, or `None` for
/// zero, negative, or non-finite rates.
pub fn refresh_interval_from_hz(hertz : Double) -> Int64? {
  if hertz <= 0.0 || hertz != hertz || hertz == 1.0 / 0.0 {
    None
  } else {
    Some((1_000_000_000.0 / hertz).to_int64())
  }
}
