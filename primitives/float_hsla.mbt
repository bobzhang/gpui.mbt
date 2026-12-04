///|
/// A hue/saturation/lightness/alpha color. Channels are unit values.
pub(all) struct FloatHsla {
  h : Double
  s : Double
  l : Double
  a : Double
}

///|
pub fn FloatHsla::new(
  h : Double,
  s : Double,
  l : Double,
  a : Double,
) -> FloatHsla {
  { h, s, l, a, }
}

///|
pub fn positive_mod(value : Double, modulus : Double) -> Double {
  let remainder = value % modulus
  if remainder < 0.0 {
    remainder + modulus
  } else {
    remainder
  }
}

///|
/// Return the same color with alpha multiplied by a clamped factor.
pub fn FloatHsla::opacity(self : FloatHsla, factor : Double) -> FloatHsla {
  let clamped = if factor < 0.0 {
    0.0
  } else if factor > 1.0 {
    1.0
  } else {
    factor
  }
  { ..self, a: self.a * clamped, }
}

///|
/// Convert an RGBA color to HSLA using the same channel math as the upstream
/// `Hsla::from(Rgba)` conversion.
pub fn FloatColor::to_hsla(self : FloatColor) -> FloatHsla {
  let max = if self.red > self.green {
    if self.red > self.blue {
      self.red
    } else {
      self.blue
    }
  } else if self.green > self.blue {
    self.green
  } else {
    self.blue
  }
  let min = if self.red < self.green {
    if self.red < self.blue {
      self.red
    } else {
      self.blue
    }
  } else if self.green < self.blue {
    self.green
  } else {
    self.blue
  }
  let delta = max - min
  let l = (max + min) / 2.0
  let s = if l == 0.0 || l == 1.0 {
    0.0
  } else if l < 0.5 {
    delta / (2.0 * l)
  } else {
    delta / (2.0 - 2.0 * l)
  }
  let h = if delta == 0.0 {
    0.0
  } else if max == self.red {
    positive_mod((self.green - self.blue) / delta, 6.0) / 6.0
  } else if max == self.green {
    ((self.blue - self.red) / delta + 2.0) / 6.0
  } else {
    ((self.red - self.green) / delta + 4.0) / 6.0
  }
  { h, s, l, a: self.alpha, }
}
