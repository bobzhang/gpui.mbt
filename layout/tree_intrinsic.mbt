///|
/// Before laying out a flex line, fill intrinsic fallbacks for auto dimensions
/// of container children from descendant content. Explicit points and percent
/// dimensions keep the behavior of the regular definite flex line.
fn measure_direct_items(
  nodes_for_parent : Array[FlexTreeNode],
  direction : FlowDirection,
  all_nodes : Array[FlexTreeNode],
  parent_depth : Int32,
) -> Result[Array[FlexItem], TreeLayoutError] {
  let items : Array[FlexItem] = []
  let mut failure : TreeLayoutError? = None
  for node in nodes_for_parent {
    if failure is None {
      match
        measure_item_intrinsic(node, direction, all_nodes, parent_depth + 1) {
        Err(error) => failure = Some(error)
        Ok(item) => items.push(item)
      }
    }
  }
  match failure {
    Some(error) => Err(error)
    None => Ok(items)
  }
}

///|
fn measure_item_intrinsic(
  node : FlexTreeNode,
  parent_direction : FlowDirection,
  all_nodes : Array[FlexTreeNode],
  depth : Int32,
) -> Result[FlexItem, TreeLayoutError] {
  let item = node.item
  let mut width = item.intrinsic.width()
  let mut height = item.intrinsic.height()
  let width_axis = match parent_direction {
    Row | RowReverse => item.main
    Column | ColumnReverse => item.cross
  }
  let height_axis = match parent_direction {
    Row | RowReverse => item.cross
    Column | ColumnReverse => item.main
  }
  let mut failure : TreeLayoutError? = None
  match (width_axis, node.children_style) {
    (Auto, Some(style)) =>
      match
        measure_container_axis(node.id(), style, WidthAxis, all_nodes, depth) {
        Err(error) => failure = Some(error)
        Ok(value) => width = value
      }
    _ => ()
  }
  match (height_axis, node.children_style) {
    (Auto, Some(style)) if failure is None =>
      match
        measure_container_axis(node.id(), style, HeightAxis, all_nodes, depth) {
        Err(error) => failure = Some(error)
        Ok(value) => height = value
      }
    _ => ()
  }
  match failure {
    Some(error) => Err(error)
    None =>
      match @primitives.Size::new(width, height) {
        Err(_) => Err(GeometryFailure)
        Ok(intrinsic) => Ok(item.with_intrinsic(intrinsic))
      }
  }
}

///|
priv enum MeasureAxis {
  WidthAxis
  HeightAxis
}

///|
// Explicit bases in a nowrap, completely inflexible intrinsic line have a
// bounded max-content contribution. Other intrinsic flex negotiation is not
// implemented. Auto-only flexible/wrapped lines retain prior measurement.
fn intrinsic_zero_flex_mode(
  style : FlexTreeStyle,
  items : Array[FlexItem],
) -> Result[Bool, TreeLayoutError] {
  let mut has_explicit_basis = false
  for item in items {
    match item.flex_basis {
      Auto => ()
      Points(_) | Percent(_) => has_explicit_basis = true
    }
  }
  let mut bounded = style.wrap is NoWrap
  for item in items {
    if item.grow != 0.0 || item.shrink != 0.0 {
      bounded = false
    }
  }
  if has_explicit_basis && !bounded {
    Err(UnsupportedIntrinsicFlexBasis)
  } else {
    Ok(bounded)
  }
}

///|
// The preferred authored main size can enlarge a zero-flex child's intrinsic
// contribution beyond its point basis. Its max-main limit bounds the eventual
// child box, not this contribution (pinned GPUI/Taffy max-content behavior).
fn intrinsic_point_contribution(
  item : FlexItem,
  preferred : Double?,
) -> Result[Double, TreeLayoutError] {
  let authored = preferred.unwrap_or(0.0)
  match item.resolved_flex_basis(authored, 0.0) {
    Err(error) => Err(Flex(error))
    Ok(basis) => Ok(if basis > authored { basis } else { authored })
  }
}

///|
// An unresolved percentage basis uses the authored main size during intrinsic
// measurement, but is retained for final layout against the measured parent.
// Only definite authored sizes and empty Auto leaves are qualified here;
// content-dependent and nested Auto fallback remain explicitly unsupported.
fn intrinsic_percent_contribution(
  item : FlexItem,
  preferred : Double?,
  has_children : Bool,
  direction : FlowDirection,
) -> Result[Double, TreeLayoutError] {
  let intrinsic_main = if direction.is_row() {
    item.intrinsic.width()
  } else {
    item.intrinsic.height()
  }
  match preferred {
    Some(value) => Ok(value)
    None =>
      if has_children || intrinsic_main != 0.0 {
        Err(UnsupportedIntrinsicFlexBasis)
      } else {
        Ok(0.0)
      }
  }
}

///|
/// Measure only the requested physical axis. This is important for mixed
/// definite/auto containers: a percentage on a definite orthogonal axis is
/// left for layout, while an authored percentage dimension against the measured auto axis fails.
fn measure_container_axis(
  parent_id : UInt64,
  style : FlexTreeStyle,
  axis : MeasureAxis,
  nodes : Array[FlexTreeNode],
  depth : Int32,
) -> Result[Double, TreeLayoutError] {
  if depth > MAX_FLEX_TREE_DEPTH {
    Err(TreeTooDeep)
  } else {
    let axis_is_main = match (style.direction, axis) {
      (Row, WidthAxis)
      | (RowReverse, WidthAxis)
      | (Column, HeightAxis)
      | (ColumnReverse, HeightAxis) => true
      _ => false
    }
    let zero_flex_mode = if axis_is_main {
      let items : Array[FlexItem] = []
      for node in nodes {
        if node.parent == parent_id {
          items.push(node.item)
        }
      }
      match intrinsic_zero_flex_mode(style, items) {
        Err(error) => return Err(error)
        Ok(value) => value
      }
    } else {
      false
    }
    let mut count = 0
    let mut total = 0.0
    let mut maximum = 0.0
    let mut failure : TreeLayoutError? = None
    for node in nodes {
      if node.parent == parent_id && failure is None {
        count += 1
        let item = node.item
        let (dimension, minimum, maximum_value) = if axis_is_main {
          (item.main, item.min_main, item.max_main)
        } else {
          (item.cross, item.min_cross, item.max_cross)
        }
        if !valid_limits(minimum, maximum_value) {
          failure = Some(Flex(InvalidMinMax))
        } else {
          match resolve_dimension(dimension, None) {
            Err(error) => failure = Some(Flex(error))
            Ok(resolved) => {
              let natural = if zero_flex_mode && item.flex_basis is Points(_) {
                intrinsic_point_contribution(item, resolved)
              } else if zero_flex_mode && item.flex_basis is Percent(_) {
                intrinsic_percent_contribution(
                  item,
                  resolved,
                  node.children_style is Some(_),
                  style.direction,
                )
              } else {
                match resolved {
                  Some(value) => Ok(value)
                  None =>
                    measure_child_intrinsic_axis(node, axis, nodes, depth + 1)
                }
              }
              match natural {
                Err(error) => failure = Some(error)
                Ok(value) => {
                  let bounded = if zero_flex_mode {
                    if value < minimum {
                      minimum
                    } else {
                      value
                    }
                  } else {
                    clamp_once(value, minimum, maximum_value)
                  }
                  if !finite(bounded) {
                    failure = Some(Flex(NonFiniteValue))
                  } else if axis_is_main {
                    total += bounded
                    if !finite(total) {
                      failure = Some(Flex(NonFiniteValue))
                    }
                  } else if bounded > maximum {
                    maximum = bounded
                  }
                }
              }
            }
          }
        }
      }
    }
    match failure {
      Some(error) => Err(error)
      None => {
        let horizontal_insets = style.padding.left() +
          style.padding.right() +
          style.border.left() +
          style.border.right()
        let vertical_insets = style.padding.top() +
          style.padding.bottom() +
          style.border.top() +
          style.border.bottom()
        let insets = match axis {
          WidthAxis => horizontal_insets
          HeightAxis => vertical_insets
        }
        let gaps = if axis_is_main && count > 1 {
          (count - 1).to_double() *
          (if style.direction.is_row() { style.gap_x } else { style.gap_y })
        } else {
          0.0
        }
        let content = if axis_is_main { total + gaps } else { maximum }
        let measured = content + insets
        if !finite(horizontal_insets) ||
          !finite(vertical_insets) ||
          !finite(gaps) ||
          !finite(measured) {
          Err(Flex(NonFiniteValue))
        } else {
          Ok(measured)
        }
      }
    }
  }
}

///|
fn measure_child_intrinsic_axis(
  node : FlexTreeNode,
  axis : MeasureAxis,
  nodes : Array[FlexTreeNode],
  depth : Int32,
) -> Result[Double, TreeLayoutError] {
  match node.children_style {
    Some(style) => measure_container_axis(node.id(), style, axis, nodes, depth)
    None =>
      if tree_has_direct_children(node.id(), nodes) {
        Err(MissingContainer)
      } else {
        Ok(
          match axis {
            WidthAxis => node.item.intrinsic.width()
            HeightAxis => node.item.intrinsic.height()
          },
        )
      }
  }
}

///|
fn validate_tree_preorder(
  root_id : UInt64,
  nodes : Array[FlexTreeNode],
) -> Result[Unit, TreeLayoutError] {
  let seen : Array[UInt64] = [root_id]
  let mut ancestors : Array[UInt64] = [root_id]
  let mut failure : TreeLayoutError? = None
  let mut index = 0
  while index < nodes.length() && failure is None {
    let node = nodes[index]
    let id = node.id()
    let mut duplicate = false
    let mut seen_index = 0
    while seen_index < seen.length() && !duplicate {
      if seen[seen_index] == id {
        duplicate = true
      }
      seen_index += 1
    }
    if duplicate {
      failure = Some(DuplicateId)
    } else {
      let mut parent_depth = -1
      let mut ancestor_index = ancestors.length()
      while ancestor_index > 0 && parent_depth < 0 {
        ancestor_index -= 1
        if ancestors[ancestor_index] == node.parent {
          parent_depth = ancestor_index
        }
      }
      if parent_depth < 0 {
        let mut parent_seen = false
        seen_index = 0
        while seen_index < seen.length() && !parent_seen {
          if seen[seen_index] == node.parent {
            parent_seen = true
          }
          seen_index += 1
        }
        failure = if parent_seen {
          Some(InvalidPreorder)
        } else {
          Some(MissingParent)
        }
      } else if parent_depth >= MAX_FLEX_TREE_DEPTH {
        failure = Some(TreeTooDeep)
      } else {
        let next : Array[UInt64] = []
        let mut depth = 0
        while depth <= parent_depth {
          next.push(ancestors[depth])
          depth += 1
        }
        next.push(id)
        ancestors = next
        seen.push(id)
      }
    }
    index += 1
  }
  match failure {
    Some(error) => Err(error)
    None => Ok(())
  }
}

///|
fn tree_has_direct_children(id : UInt64, nodes : Array[FlexTreeNode]) -> Bool {
  let mut found = false
  let mut index = 0
  while index < nodes.length() && !found {
    if nodes[index].parent == id {
      found = true
    }
    index += 1
  }
  found
}

///|
fn copy_tree_boxes(values : Array[TreeLayoutBox]) -> Array[TreeLayoutBox] {
  let copy : Array[TreeLayoutBox] = []
  for value in values {
    copy.push(value)
  }
  copy
}

///|
// Select only subtrees that were previously rejected: a Percent basis on the
// intrinsically measured main axis of a nested flex container. Orientation is
// resolved in physical axes, so an Auto orthogonal cross axis is not enough.
// Preorder validation has already run before this helper is used.
fn intrinsic_percent_precision_ids(
  root_id : UInt64,
  root_direction : FlowDirection?,
  nodes : Array[FlexTreeNode],
) -> Array[UInt64] {
  let selected : Array[UInt64] = []
  for node in nodes {
    if selected.contains(node.parent) {
      selected.push(node.id())
    } else {
      match node.children_style {
        None => ()
        Some(style) => {
          let mut parent_direction = if node.parent == root_id {
            root_direction
          } else {
            None
          }
          for parent in nodes {
            if parent.id() == node.parent {
              parent_direction = parent.children_style.map(fn(value) {
                value.direction
              })
            }
          }
          match parent_direction {
            None => ()
            Some(direction) => {
              let axis = if direction.is_row() == style.direction.is_row() {
                node.item.main
              } else {
                node.item.cross
              }
              if axis is Auto {
                let mut has_percent = false
                for child in nodes {
                  if child.parent == node.id() &&
                    child.item.flex_basis is Percent(_) {
                    has_percent = true
                  }
                }
                if has_percent {
                  selected.push(node.id())
                }
              }
            }
          }
        }
      }
    }
  }
  selected
}

///|
// GPUI exposes Pixels as f32, including the final device-to-logical division.
// Apply that representation only to newly supported intrinsic-Percent
// subtrees in device-scale entry points. Raw Double layout and saved unsnapped
// rectangles retain their prior precision; unrelated siblings are unchanged.
fn intrinsic_percent_logical_bounds(
  bounds : @primitives.Rect,
  selected : Bool,
) -> Result[@primitives.Rect, TreeLayoutError] {
  if !selected {
    Ok(bounds)
  } else {
    match
      @primitives.Rect::new(
        Float::from_double(bounds.left()).to_double(),
        Float::from_double(bounds.top()).to_double(),
        Float::from_double(bounds.size().width()).to_double(),
        Float::from_double(bounds.size().height()).to_double(),
      ) {
      Ok(value) => Ok(value)
      Err(_) => Err(GeometryFailure)
    }
  }
}
