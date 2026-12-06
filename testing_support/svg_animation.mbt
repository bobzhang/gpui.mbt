///|
/// Rotation poses at quarter turns of a 1s rotation.
pub fn rotation_quarters() -> Array[Array[Double]] {
  [
    [1.0, 0.0, 0.0, 1.0],
    [0.0, -1.0, 1.0, 0.0],
    [-1.0, 0.0, 0.0, -1.0],
    [0.0, 1.0, -1.0, 0.0],
  ]
}

///|
/// EaseOutQuint scale at the halfway point.
pub fn ease_out_quint_half_scale() -> Double {
  1.0 + 0.5 * (1.0 - 0.03125)
}

///|
/// Heartbeat amount (1.0..) at the sampled times.
pub fn heartbeat_amounts() -> Array[Double] {
  [1.0, 1.12, 1.07, 1.0]
}

///|
/// Scene presents at the least capped animation's interval.
pub fn scene_frame_interval_ms() -> Int32 {
  50
}
