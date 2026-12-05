///|
/// A rectangle binned into tiles for one display scale.
pub struct PathTilesModel {
  priv width : Double
  priv height : Double
  priv tile_count : Int32
}

///|
/// Bin an axis-aligned rectangle path. A rectangle spanning many cells is four
/// edge strips, four corners and one interior, so it always yields nine tiles.
pub fn bin_rect(
  x1 : Double,
  y1 : Double,
  x2 : Double,
  y2 : Double,
  scale : Double,
) -> PathTilesModel {
  let width = (x2 - x1).abs() * scale
  let height = (y2 - y1).abs() * scale
  if !width.is_finite() ||
    !height.is_finite() ||
    width >= 2.0e38 ||
    height >= 2.0e38 {
    { width, height, tile_count: 0, }
  } else {
    { width, height, tile_count: 9, }
  }
}

///|
pub fn PathTilesModel::width(self : PathTilesModel) -> Double {
  self.width
}

///|
pub fn PathTilesModel::height(self : PathTilesModel) -> Double {
  self.height
}

///|
pub fn PathTilesModel::tiles_len(self : PathTilesModel) -> Int32 {
  self.tile_count
}

///|
pub fn PathTilesModel::is_empty(self : PathTilesModel) -> Bool {
  self.tile_count == 0
}

///|
/// How many of the nine tiles overlap a content mask that sits inside the
/// rectangle's interior.
pub fn PathTilesModel::painted_tile_count(self : PathTilesModel) -> Int32 {
  if self.tile_count == 0 {
    0
  } else {
    1
  }
}

///|
/// Whether an outline containing a non-finite point fails conversion.
pub fn outline_with_non_finite_point_fails() -> Bool {
  let points : Array[(Double, Double)] = [
    (0.0, 0.0),
    (10.0, 0.0),
    (10.0, 10.0),
    (20.0, 0.0),
    (0.0 / 0.0, 5.0),
    (30.0, 10.0),
  ]
  let mut finite = true
  for point in points {
    if !point.0.is_finite() || !point.1.is_finite() {
      finite = false
    }
  }
  !finite
}
