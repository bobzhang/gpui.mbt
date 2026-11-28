///|
/// Errors produced by the platform-neutral M2 flex-line layout foundation.
#derive(Eq)
pub enum LayoutError {
  NonFiniteValue
  NegativeValue
  InvalidMinMax
  IndefinitePercentage
  DuplicateId
  GeometryFailure
}

///|
pub extend LayoutError with Eq::{not_equal, equal}

///|
/// Main-axis flow for a one-dimensional flex container.
#derive(Eq)
pub enum FlowDirection {
  Row
  Column
  RowReverse
  ColumnReverse
}

///|
pub extend FlowDirection with Eq::{not_equal, equal}

///|
pub fn FlowDirection::row() -> FlowDirection {
  Row
}

///|
pub fn FlowDirection::column() -> FlowDirection {
  Column
}

///|
/// Place source-order items right-to-left within each line. Justification
/// retains its physical Start/End meaning.
pub fn FlowDirection::row_reverse() -> FlowDirection {
  RowReverse
}

///|
/// Place source-order items bottom-to-top within each line. Justification
/// retains its physical Start/End meaning.
pub fn FlowDirection::column_reverse() -> FlowDirection {
  ColumnReverse
}

///|
fn FlowDirection::is_row(self : FlowDirection) -> Bool {
  self is Row || self is RowReverse
}

///|
fn FlowDirection::is_reverse(self : FlowDirection) -> Bool {
  self is RowReverse || self is ColumnReverse
}

///|
/// Whether flex items stay on one line or form additional cross-axis lines.
/// Recursive intrinsic measurement currently retains its existing no-wrap
/// approximation for auto-sized containers.
#derive(Eq)
pub enum FlexWrap {
  NoWrap
  Wrap
  WrapReverse
}

///|
pub extend FlexWrap with Eq::{not_equal, equal}

///|
pub fn FlexWrap::no_wrap() -> FlexWrap {
  NoWrap
}

///|
pub fn FlexWrap::wrap() -> FlexWrap {
  Wrap
}

///|
pub fn FlexWrap::wrap_reverse() -> FlexWrap {
  WrapReverse
}

///|
/// Main-axis placement of remaining space, including negative overflow space.
#derive(Eq)
pub enum JustifyContent {
  Start
  Center
  End
  SpaceBetween
  SpaceAround
  SpaceEvenly
  FlexStart
  FlexEnd
}

///|
pub extend JustifyContent with Eq::{not_equal, equal}

///|
pub fn JustifyContent::start() -> JustifyContent {
  Start
}

///|
pub fn JustifyContent::center() -> JustifyContent {
  Center
}

///|
pub fn JustifyContent::end() -> JustifyContent {
  End
}

///|
pub fn JustifyContent::space_between() -> JustifyContent {
  SpaceBetween
}

///|
/// Distribute positive free space with half-sized outer spaces. An overflowing
/// line falls back to start; a fitting singleton is centered.
pub fn JustifyContent::space_around() -> JustifyContent {
  SpaceAround
}

///|
/// Distribute positive free space equally before, between, and after items.
/// An overflowing line falls back to start; a fitting singleton is centered.
pub fn JustifyContent::space_evenly() -> JustifyContent {
  SpaceEvenly
}

///|
/// Anchor at the flex main-start edge (right/bottom for reverse flow).
/// Unlike physical `start`, this follows the container's flow direction.
pub fn JustifyContent::flex_start() -> JustifyContent {
  FlexStart
}

///|
/// Anchor at the flex main-end edge (left/top for reverse flow).
/// Negative free space is preserved: overflow stays opposite this edge.
pub fn JustifyContent::flex_end() -> JustifyContent {
  FlexEnd
}

///|
/// Cross-axis placement for all items in this first bounded subset.
#derive(Eq)
pub enum AlignItems {
  Start
  Center
  End
  Stretch
}

///|
pub extend AlignItems with Eq::{not_equal, equal}

///|
pub fn AlignItems::start() -> AlignItems {
  Start
}

///|
pub fn AlignItems::center() -> AlignItems {
  Center
}

///|
pub fn AlignItems::end() -> AlignItems {
  End
}

///|
pub fn AlignItems::stretch() -> AlignItems {
  Stretch
}

///|
/// Per-item cross-axis alignment. Auto inherits the container's alignment.
/// Start/End are physical; FlexStart/FlexEnd follow wrap-reverse. Stretch
/// resizes only auto cross dimensions and retains cross-axis min/max limits.
#derive(Eq)
pub enum AlignSelf {
  Auto
  Start
  Center
  End
  Stretch
  FlexStart
  FlexEnd
}

///|
pub extend AlignSelf with Eq::{not_equal, equal}

///|
pub fn AlignSelf::auto() -> AlignSelf {
  Auto
}

///|
pub fn AlignSelf::start() -> AlignSelf {
  Start
}

///|
pub fn AlignSelf::center() -> AlignSelf {
  Center
}

///|
pub fn AlignSelf::end() -> AlignSelf {
  End
}

///|
pub fn AlignSelf::stretch() -> AlignSelf {
  Stretch
}

///|
pub fn AlignSelf::flex_start() -> AlignSelf {
  FlexStart
}

///|
pub fn AlignSelf::flex_end() -> AlignSelf {
  FlexEnd
}

///|
/// Cross-axis placement of wrapped lines. Start and End are flex-relative,
/// including under wrap-reverse; Center and End retain signed overflow space.
/// Stretch is the default. Distributed modes preserve natural line sizes;
/// they and Stretch use safe physical-start placement on overflow.
#derive(Eq)
pub enum AlignContent {
  Start
  Center
  End
  Stretch
  SpaceBetween
  SpaceAround
  SpaceEvenly
}

///|
pub extend AlignContent with Eq::{not_equal, equal}

///|
pub fn AlignContent::start() -> AlignContent {
  Start
}

///|
pub fn AlignContent::center() -> AlignContent {
  Center
}

///|
pub fn AlignContent::end() -> AlignContent {
  End
}

///|
pub fn AlignContent::stretch() -> AlignContent {
  Stretch
}

///|
/// Distribute positive free cross space between wrapped lines. A fitting
/// singleton stays at flex-start; overflow falls back to physical start.
pub fn AlignContent::space_between() -> AlignContent {
  SpaceBetween
}

///|
/// Distribute positive free cross space with half-sized outer spaces.
/// A fitting singleton is centered; overflow falls back to physical start.
pub fn AlignContent::space_around() -> AlignContent {
  SpaceAround
}

///|
/// Distribute positive free cross space equally before, between, and after
/// wrapped lines. A fitting singleton is centered; overflow uses physical start.
pub fn AlignContent::space_evenly() -> AlignContent {
  SpaceEvenly
}

///|
/// A logical dimension. Percent values use 1.0 == 100%.
#derive(Eq)
pub enum Dimension {
  Auto
  Points(Double)
  Percent(Double)
}

///|
pub extend Dimension with Eq::{not_equal, equal}

///|
pub fn Dimension::auto() -> Dimension {
  Auto
}

///|
pub fn Dimension::points(value : Double) -> Result[Dimension, LayoutError] {
  if !finite(value) {
    Err(NonFiniteValue)
  } else if value < 0.0 {
    Err(NegativeValue)
  } else {
    Ok(Points(value))
  }
}

///|
pub fn Dimension::percent(value : Double) -> Result[Dimension, LayoutError] {
  if !finite(value) {
    Err(NonFiniteValue)
  } else if value < 0.0 {
    Err(NegativeValue)
  } else {
    Ok(Percent(value))
  }
}

///|
/// Resolve a logical dimension. Auto remains unresolved; percentages require
/// a definite containing extent.
pub fn resolve_dimension(
  dimension : Dimension,
  containing : Double?,
) -> Result[Double?, LayoutError] {
  match dimension {
    Auto => Ok(None)
    Points(value) =>
      if !finite(value) {
        Err(NonFiniteValue)
      } else if value < 0.0 {
        Err(NegativeValue)
      } else {
        Ok(Some(value))
      }
    Percent(ratio) =>
      if !finite(ratio) {
        Err(NonFiniteValue)
      } else if ratio < 0.0 {
        Err(NegativeValue)
      } else {
        match containing {
          None => Err(IndefinitePercentage)
          Some(base) =>
            if !finite(base) {
              Err(NonFiniteValue)
            } else if base < 0.0 {
              Err(NegativeValue)
            } else {
              let value = base * ratio
              if finite(value) {
                Ok(Some(value))
              } else {
                Err(NonFiniteValue)
              }
            }
        }
      }
  }
}

///|
/// Logical padding/border insets.
#derive(Eq)
pub struct Insets {
  top : Double
  right : Double
  bottom : Double
  left : Double
}

///|
pub extend Insets with Eq::{not_equal, equal}

///|
pub fn Insets::zero() -> Insets {
  { top: 0.0, right: 0.0, bottom: 0.0, left: 0.0, }
}

///|
pub fn Insets::all(value : Double) -> Result[Insets, LayoutError] {
  Insets::new(value, value, value, value)
}

///|
pub fn Insets::new(
  top : Double,
  right : Double,
  bottom : Double,
  left : Double,
) -> Result[Insets, LayoutError] {
  if !finite(top) || !finite(right) || !finite(bottom) || !finite(left) {
    Err(NonFiniteValue)
  } else if top < 0.0 || right < 0.0 || bottom < 0.0 || left < 0.0 {
    Err(NegativeValue)
  } else {
    Ok({ top, right, bottom, left, })
  }
}

///|
pub fn Insets::top(self : Insets) -> Double {
  self.top
}

///|
pub fn Insets::right(self : Insets) -> Double {
  self.right
}

///|
pub fn Insets::bottom(self : Insets) -> Double {
  self.bottom
}

///|
pub fn Insets::left(self : Insets) -> Double {
  self.left
}

///|
/// Independent flex base size. Auto uses the main dimension, then intrinsic
/// size. Percent is a ratio of the definite container inner main extent;
/// content basis is not represented. Intrinsic point bases require nowrap
/// lines whose direct children all have zero grow and shrink.
#derive(Eq)
pub enum FlexBasis {
  Auto
  Points(Double)
  Percent(Double)
}

///|
pub extend FlexBasis with Eq::{not_equal, equal}

///|
pub fn FlexBasis::auto() -> FlexBasis {
  Auto
}

///|
pub fn FlexBasis::points(value : Double) -> Result[FlexBasis, LayoutError] {
  if !finite(value) {
    Err(NonFiniteValue)
  } else if value < 0.0 {
    Err(NegativeValue)
  } else {
    Ok(Points(value))
  }
}

///|
/// Set a ratio of the containing inner main extent (1.0 means 100%). Ratios
/// above one are valid; flex shrink and main limits apply after resolution.
pub fn FlexBasis::percent(ratio : Double) -> Result[FlexBasis, LayoutError] {
  if !finite(ratio) {
    Err(NonFiniteValue)
  } else if ratio < 0.0 {
    Err(NegativeValue)
  } else {
    Ok(Percent(ratio))
  }
}
