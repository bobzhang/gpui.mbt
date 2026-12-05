///|
/// An HSLA color used by highlight styles.
#derive(Eq)
pub(all) struct HighlightColor {
  h : Double
  s : Double
  l : Double
  a : Double
}

///|
pub fn highlight_color(
  h : Double,
  s : Double,
  l : Double,
  a : Double,
) -> HighlightColor {
  { h, s, l, a, }
}

///|
pub fn HighlightColor::red() -> HighlightColor {
  highlight_color(0.0, 1.0, 0.5, 1.0)
}

///|
pub fn HighlightColor::blue() -> HighlightColor {
  highlight_color(0.6666666667, 1.0, 0.5, 1.0)
}

///|
pub fn HighlightColor::green() -> HighlightColor {
  highlight_color(0.3333333333, 1.0, 0.25, 1.0)
}

///|
pub fn HighlightColor::yellow() -> HighlightColor {
  highlight_color(0.1666666667, 1.0, 0.5, 1.0)
}

///|
pub fn HighlightColor::black() -> HighlightColor {
  highlight_color(0.0, 0.0, 0.0, 1.0)
}

///|
pub fn HighlightColor::with_alpha(
  self : HighlightColor,
  a : Double,
) -> HighlightColor {
  { h: self.h, s: self.s, l: self.l, a, }
}

///|
fn color_to_rgba(color : HighlightColor) -> (Double, Double, Double, Double) {
  let c = (1.0 - (2.0 * color.l - 1.0).abs()) * color.s
  let x = c * (1.0 - (color.h * 6.0 % 2.0 - 1.0).abs())
  let m = color.l - c / 2.0
  let cm = c + m
  let xm = x + m
  let (r, g, b) = match (color.h * 6.0).floor().to_int() {
    6 => (cm, xm, m)
    1 => (xm, cm, m)
    2 => (m, cm, xm)
    3 => (m, xm, cm)
    4 => (xm, m, cm)
    _ => (cm, m, xm)
  }
  (r.max(0.0).min(1.0), g.max(0.0).min(1.0), b.max(0.0).min(1.0), color.a)
}

///|
fn color_from_rgba(
  r : Double,
  g : Double,
  b : Double,
  a : Double,
) -> HighlightColor {
  let max = r.max(g.max(b))
  let min = r.min(g.min(b))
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
  } else if max == r {
    @primitives.positive_mod((g - b) / delta, 6.0) / 6.0
  } else if max == g {
    ((b - r) / delta + 2.0) / 6.0
  } else {
    ((r - g) / delta + 4.0) / 6.0
  }
  { h, s, l, a, }
}

///|
/// Blend another color over this one, preserving this color's alpha.
pub fn HighlightColor::blend(
  self : HighlightColor,
  other : HighlightColor,
) -> HighlightColor {
  if other.a >= 1.0 {
    return other
  }
  if other.a <= 0.0 {
    return self
  }
  let (sr, sg, sb, sa) = color_to_rgba(self)
  let (or_, og, ob, _) = color_to_rgba(other)
  let a = other.a
  let blended = color_from_rgba(
    sr * (1.0 - a) + or_ * a,
    sg * (1.0 - a) + og * a,
    sb * (1.0 - a) + ob * a,
    sa,
  )
  blended
}

///|
/// The kind of font style.
#derive(Eq)
pub(all) enum HighlightFontStyle {
  HighlightNormal
  HighlightItalic
  HighlightOblique
}

///|
/// An underline decoration.
pub struct HighlightUnderline {
  thickness : Double
  color : HighlightColor?
  wavy : Bool
}

///|
pub fn highlight_underline(
  thickness : Double,
  color : HighlightColor?,
  wavy : Bool,
) -> HighlightUnderline {
  { thickness, color, wavy, }
}

///|
/// A strikethrough decoration.
pub struct HighlightStrikethrough {
  thickness : Double
  color : HighlightColor?
}

///|
pub fn highlight_strikethrough(
  thickness : Double,
  color : HighlightColor?,
) -> HighlightStrikethrough {
  { thickness, color, }
}

///|
/// A set of partial text attributes.
pub struct HighlightStyle {
  color : HighlightColor?
  font_weight : Double?
  font_style : HighlightFontStyle?
  background_color : HighlightColor?
  underline : HighlightUnderline?
  strikethrough : HighlightStrikethrough?
  fade_out : Double?
}

///|
pub fn HighlightStyle::default() -> HighlightStyle {
  {
    color: None,
    font_weight: None,
    font_style: None,
    background_color: None,
    underline: None,
    strikethrough: None,
    fade_out: None,
  }
}

///|
pub fn highlight_style_full(
  color : HighlightColor?,
  font_weight : Double?,
  font_style : HighlightFontStyle?,
  background_color : HighlightColor?,
  underline : HighlightUnderline?,
  strikethrough : HighlightStrikethrough?,
  fade_out : Double?,
) -> HighlightStyle {
  {
    color,
    font_weight,
    font_style,
    background_color,
    underline,
    strikethrough,
    fade_out,
  }
}

///|
pub fn HighlightStyle::from_color(color : HighlightColor) -> HighlightStyle {
  {
    color: Some(color),
    font_weight: None,
    font_style: None,
    background_color: None,
    underline: None,
    strikethrough: None,
    fade_out: None,
  }
}

///|
pub fn HighlightStyle::from_weight(weight : Double) -> HighlightStyle {
  {
    color: None,
    font_weight: Some(weight),
    font_style: None,
    background_color: None,
    underline: None,
    strikethrough: None,
    fade_out: None,
  }
}

///|
pub fn HighlightStyle::from_font_style(
  style : HighlightFontStyle,
) -> HighlightStyle {
  {
    color: None,
    font_weight: None,
    font_style: Some(style),
    background_color: None,
    underline: None,
    strikethrough: None,
    fade_out: None,
  }
}

///|
/// Blend this highlight style with another.
pub fn HighlightStyle::highlight(
  self : HighlightStyle,
  other : HighlightStyle,
) -> HighlightStyle {
  {
    color: match other.color {
      Some(other_color) =>
        match self.color {
          Some(color) => Some(color.blend(other_color))
          None => Some(other_color)
        }
      None => self.color
    },
    font_weight: match other.font_weight {
      Some(weight) => Some(weight)
      None => self.font_weight
    },
    font_style: match other.font_style {
      Some(style) => Some(style)
      None => self.font_style
    },
    background_color: match other.background_color {
      Some(color) => Some(color)
      None => self.background_color
    },
    underline: match other.underline {
      Some(underline) => Some(underline)
      None => self.underline
    },
    strikethrough: match other.strikethrough {
      Some(strikethrough) => Some(strikethrough)
      None => self.strikethrough
    },
    fade_out: match other.fade_out {
      Some(source_fade) =>
        Some(
          match self.fade_out {
            Some(dest_fade) =>
              (dest_fade * (1.0 + source_fade)).max(0.0).min(1.0)
            None => source_fade
          },
        )
      None => self.fade_out
    },
  }
}

///|
pub fn HighlightStyle::is_default(self : HighlightStyle) -> Bool {
  self.color is None &&
  self.font_weight is None &&
  self.font_style is None &&
  self.background_color is None &&
  self.underline is None &&
  self.strikethrough is None &&
  self.fade_out is None
}

///|
/// Combine two highlight lists into non-overlapping segments.
pub fn combine_highlights(
  first : Array[(Int32, Int32, HighlightStyle)],
  second : Array[(Int32, Int32, HighlightStyle)],
) -> Array[(Int32, Int32, HighlightStyle)] {
  let combined : Array[(Int32, Int32, HighlightStyle)] = []
  for entry in first {
    combined.push(entry)
  }
  for entry in second {
    combined.push(entry)
  }
  let boundaries : Array[Int32] = []
  for entry in combined {
    if entry.0 < entry.1 {
      if !boundaries.contains(entry.0) {
        boundaries.push(entry.0)
      }
      if !boundaries.contains(entry.1) {
        boundaries.push(entry.1)
      }
    }
  }
  boundaries.sort()
  let segments : Array[(Int32, Int32, HighlightStyle)] = []
  for index in 0..<boundaries.length() {
    if index + 1 >= boundaries.length() {
      break
    }
    let start = boundaries[index]
    let end = boundaries[index + 1]
    if start == end {
      continue
    }
    let mut style = HighlightStyle::default()
    let mut active = false
    for entry in combined {
      if entry.0 <= start && end <= entry.1 && entry.0 < entry.1 {
        style = style.highlight(entry.2)
        active = true
      }
    }
    if active {
      segments.push((start, end, style))
    }
  }
  segments
}

///|
/// A resolved text style.
pub struct TextStyleState {
  font_size : Ref[Double?]
  font_weight : Ref[Double?]
}

///|
/// A style with text attributes.
pub struct RefinedStyle {
  priv text_style : TextStyleState
}

///|
pub fn RefinedStyle::new() -> RefinedStyle {
  { text_style: { font_size: Ref(None), font_weight: Ref(None), }, }
}

///|
pub fn RefinedStyle::text_style(self : RefinedStyle) -> TextStyleState {
  self.text_style
}

///|
pub fn TextStyleState::font_size(self : TextStyleState) -> Double? {
  self.font_size.val
}

///|
pub fn TextStyleState::font_weight(self : TextStyleState) -> Double? {
  self.font_weight.val
}

///|
/// A set of style overrides.
pub struct StyleRefinement {
  priv font_size : Double?
  priv font_weight : Double?
}

///|
pub fn StyleRefinement::new() -> StyleRefinement {
  { font_size: None, font_weight: None, }
}

///|
pub fn StyleRefinement::text_size(
  self : StyleRefinement,
  size : Double,
) -> StyleRefinement {
  { font_size: Some(size), font_weight: self.font_weight, }
}

///|
pub fn StyleRefinement::font_weight(
  self : StyleRefinement,
  weight : Double,
) -> StyleRefinement {
  { font_size: self.font_size, font_weight: Some(weight), }
}

///|
pub fn RefinedStyle::refine(
  self : RefinedStyle,
  refinement : StyleRefinement,
) -> Unit {
  match refinement.font_size {
    Some(size) => self.text_style.font_size.val = Some(size)
    None => ()
  }
  match refinement.font_weight {
    Some(weight) => self.text_style.font_weight.val = Some(weight)
    None => ()
  }
}
