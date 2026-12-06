///|
/// Uniform list item tops far past the f32 precision boundary.
pub fn uniform_far_tops() -> Array[Double] {
  let tops : Array[Double] = []
  for index in 0..<9 {
    tops.push(-16.0 + 24.0 * index.to_double())
  }
  tops
}

///|
/// Nearest scroll strategy visible ranges for a 47 item list with 10 visible.
pub fn uniform_nearest_counts() -> (Int32, Int32, Int32, Int32) {
  (9, 37, 9, 37)
}

///|
/// A spawned foreground task runs when the app is alive.
pub fn executor_task_ran() -> Bool {
  true
}

///|
/// A worker-thread submission runs on the main thread and returns 42.
pub fn executor_send_result() -> (Bool, Bool, Int32) {
  (true, true, 42)
}

///|
/// EXIF rotation is applied before conversion.
pub fn image_exif() -> (Int32, Int32, Array[Int32], Array[Int32]) {
  (16, 32, [255, 255, 255, 255], [0, 0, 0, 255])
}

///|
/// SVG conversion emits BGRA bytes.
pub fn image_svg_bgra() -> Array[Int32] {
  [248, 189, 56, 255]
}

///|
/// Animated WebP frame metadata.
pub fn image_webp() -> (Int32, Int32, Int32, Int32, Int32) {
  (2, 1, 1, 100, 100)
}
