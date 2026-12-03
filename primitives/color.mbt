///|
/// A byte-based color channel outside the inclusive [0, 255] range.
#derive(Eq)
pub enum ColorError {
  ChannelOutOfRange
}

///|
pub extend ColorError with Eq::{not_equal, equal}

///|
/// An sRGB RGBA color with 8-bit channels.
#derive(Eq)
pub struct Color {
  red : Int32
  green : Int32
  blue : Int32
  alpha : Int32
}

///|
pub extend Color with Eq::{not_equal, equal}

///|
/// Construct an sRGB color from integer channels in [0, 255].
pub fn Color::rgba(
  red : Int32,
  green : Int32,
  blue : Int32,
  alpha : Int32,
) -> Result[Color, ColorError] {
  if !channel_is_valid(red) ||
    !channel_is_valid(green) ||
    !channel_is_valid(blue) ||
    !channel_is_valid(alpha) {
    Err(ChannelOutOfRange)
  } else {
    Ok({ red, green, blue, alpha, })
  }
}

///|
fn channel_is_valid(value : Int32) -> Bool {
  value >= 0 && value <= 255
}

///|
pub fn Color::red(self : Color) -> Int32 {
  self.red
}

///|
pub fn Color::green(self : Color) -> Int32 {
  self.green
}

///|
pub fn Color::blue(self : Color) -> Int32 {
  self.blue
}

///|
pub fn Color::alpha(self : Color) -> Int32 {
  self.alpha
}

///|
pub fn Color::is_opaque(self : Color) -> Bool {
  self.alpha == 255
}

///|
/// A malformed CSS-style hex color.
#derive(Eq)
pub(all) enum ColorParseError {
  InvalidFormat
  InvalidDigit
}

///|
pub extend ColorParseError with Eq::{not_equal, equal}

///|
/// Parse a CSS-style hex color: `#rgb`, `#rgba`, `#rrggbb`, or `#rrggbbaa`.
/// Surrounding whitespace and letter case are accepted; alpha defaults to 255.
pub fn Color::from_hex(value : String) -> Result[Color, ColorParseError] {
  let mut start = 0
  let mut end = value.length()
  while start < end && value.code_unit_at(start) == 32 {
    start = start + 1
  }
  while end > start && value.code_unit_at(end - 1) == 32 {
    end = end - 1
  }
  if end - start < 2 || value.code_unit_at(start) != 35 {
    return Err(InvalidFormat)
  }
  let digits = end - start - 1
  if digits != 3 && digits != 4 && digits != 6 && digits != 8 {
    return Err(InvalidFormat)
  }
  let read = fn(offset : Int32) -> Result[Int32, ColorParseError] {
    let code = value.code_unit_at(start + 1 + offset).to_int()
    if code >= 48 && code <= 57 {
      Ok(code - 48)
    } else if code >= 97 && code <= 102 {
      Ok(code - 87)
    } else if code >= 65 && code <= 70 {
      Ok(code - 55)
    } else {
      Err(InvalidDigit)
    }
  }
  let channels = if digits == 3 || digits == 4 {
    let values : Array[Int32] = []
    for i = 0; i < digits; i = i + 1 {
      match read(i) {
        Err(error) => return Err(error)
        Ok(value) => values.push(value * 17)
      }
    }
    values
  } else {
    let values : Array[Int32] = []
    for i = 0; i < digits / 2; i = i + 1 {
      match (read(i * 2), read(i * 2 + 1)) {
        (Ok(high), Ok(low)) => values.push(high * 16 + low)
        _ => return Err(InvalidDigit)
      }
    }
    values
  }
  let alpha = if channels.length() == 4 { channels[3] } else { 255 }
  match Color::rgba(channels[0], channels[1], channels[2], alpha) {
    Ok(color) => Ok(color)
    Err(_) => Err(InvalidDigit)
  }
}
