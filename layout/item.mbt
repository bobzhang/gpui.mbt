///|
/// One child participating in a flex line. Auto main/cross dimensions use the
/// intrinsic size unless container alignment stretches an auto cross dimension.
pub struct FlexItem {
  id : UInt64
  main : Dimension
  cross : Dimension
  intrinsic : @primitives.Size
  grow : Double
  shrink : Double
  min_main : Double
  max_main : Double?
  min_cross : Double
  max_cross : Double?
  align_self : AlignSelf
  flex_basis : FlexBasis
}

///|
pub fn FlexItem::new(
  id : UInt64,
  main : Dimension,
  cross : Dimension,
  intrinsic : @primitives.Size,
) -> FlexItem {
  {
    id,
    main,
    cross,
    intrinsic,
    grow: 0.0,
    shrink: 1.0,
    min_main: 0.0,
    max_main: None,
    min_cross: 0.0,
    max_cross: None,
    align_self: AlignSelf::Auto,
    flex_basis: FlexBasis::Auto,
  }
}

///|
pub fn FlexItem::id(self : FlexItem) -> UInt64 {
  self.id
}

///|
/// Replace the intrinsic fallback used for auto dimensions while preserving
/// the item's flex factors and min/max constraints.
pub fn FlexItem::with_intrinsic(
  self : FlexItem,
  intrinsic : @primitives.Size,
) -> FlexItem {
  {
    id: self.id,
    main: self.main,
    cross: self.cross,
    intrinsic,
    grow: self.grow,
    shrink: self.shrink,
    min_main: self.min_main,
    max_main: self.max_main,
    min_cross: self.min_cross,
    max_cross: self.max_cross,
    align_self: self.align_self,
    flex_basis: self.flex_basis,
  }
}

///|
pub fn FlexItem::with_flex(
  self : FlexItem,
  grow : Double,
  shrink : Double,
) -> Result[FlexItem, LayoutError] {
  if !finite(grow) || !finite(shrink) {
    Err(NonFiniteValue)
  } else if grow < 0.0 || shrink < 0.0 {
    Err(NegativeValue)
  } else {
    Ok({
      id: self.id,
      main: self.main,
      cross: self.cross,
      intrinsic: self.intrinsic,
      grow,
      shrink,
      min_main: self.min_main,
      max_main: self.max_main,
      min_cross: self.min_cross,
      max_cross: self.max_cross,
      align_self: self.align_self,
      flex_basis: self.flex_basis,
    })
  }
}

///|
pub fn FlexItem::with_main_limits(
  self : FlexItem,
  min : Double,
  max : Double?,
) -> Result[FlexItem, LayoutError] {
  if !valid_limits(min, max) {
    Err(InvalidMinMax)
  } else {
    Ok({
      id: self.id,
      main: self.main,
      cross: self.cross,
      intrinsic: self.intrinsic,
      grow: self.grow,
      shrink: self.shrink,
      min_main: min,
      max_main: max,
      min_cross: self.min_cross,
      max_cross: self.max_cross,
      align_self: self.align_self,
      flex_basis: self.flex_basis,
    })
  }
}

///|
pub fn FlexItem::with_cross_limits(
  self : FlexItem,
  min : Double,
  max : Double?,
) -> Result[FlexItem, LayoutError] {
  if !valid_limits(min, max) {
    Err(InvalidMinMax)
  } else {
    Ok({
      id: self.id,
      main: self.main,
      cross: self.cross,
      intrinsic: self.intrinsic,
      grow: self.grow,
      shrink: self.shrink,
      min_main: self.min_main,
      max_main: self.max_main,
      min_cross: min,
      max_cross: max,
      align_self: self.align_self,
      flex_basis: self.flex_basis,
    })
  }
}

///|
/// Override this item's cross-axis placement, or use Auto to inherit again.
pub fn FlexItem::with_align_self(
  self : FlexItem,
  align_self : AlignSelf,
) -> FlexItem {
  {
    id: self.id,
    main: self.main,
    cross: self.cross,
    intrinsic: self.intrinsic,
    grow: self.grow,
    shrink: self.shrink,
    min_main: self.min_main,
    max_main: self.max_main,
    min_cross: self.min_cross,
    max_cross: self.max_cross,
    align_self,
    flex_basis: self.flex_basis,
  }
}

///|
/// Set an independent flex base size while preserving the authored main and
/// cross dimensions. Auto restores the previous main/intrinsic resolution.
pub fn FlexItem::with_flex_basis(
  self : FlexItem,
  flex_basis : FlexBasis,
) -> FlexItem {
  { ..self, flex_basis, }
}

///|
fn FlexItem::resolved_flex_basis(
  self : FlexItem,
  fallback : Double,
  main_extent : Double,
) -> Result[Double, LayoutError] {
  match self.flex_basis {
    Auto => Ok(fallback)
    Points(value) =>
      if !finite(value) {
        Err(NonFiniteValue)
      } else if value < 0.0 {
        Err(NegativeValue)
      } else {
        Ok(value)
      }
    Percent(ratio) =>
      match resolve_dimension(Dimension::Percent(ratio), Some(main_extent)) {
        Ok(Some(resolved)) => Ok(resolved)
        Ok(None) => Err(IndefinitePercentage)
        Err(error) => Err(error)
      }
  }
}

///|
fn FlexItem::effective_align(
  self : FlexItem,
  inherited : AlignItems,
) -> AlignSelf {
  match self.align_self {
    AlignSelf::Auto =>
      match inherited {
        AlignItems::Start => AlignSelf::FlexStart
        AlignItems::Center => AlignSelf::Center
        AlignItems::End => AlignSelf::FlexEnd
        AlignItems::Stretch => AlignSelf::Stretch
      }
    value => value
  }
}
