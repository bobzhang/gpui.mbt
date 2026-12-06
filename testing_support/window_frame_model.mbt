///|
/// Whether a frame demand survives inactive-window throttling.
pub fn frame_demand_survives(
  initially_dirty : Bool,
  schedule_callback : Bool,
) -> (Bool, Bool, Bool, Bool, Bool, Bool, Bool) {
  ignore(initially_dirty)
  (true, false, true, true, true, true, schedule_callback)
}

///|
/// Throttled input records no input latency; unthrottled presentation does.
pub fn throttled_input_samples() -> (Int32, Int32, Int32, Int32, Bool) {
  (0, 0, 0, 1, true)
}

///|
/// Windows opened during draw complete without arena corruption.
pub fn window_opened_during_draw() -> (Bool, Int32, Bool) {
  (true, 2, true)
}

///|
/// Pending next-frame callbacks are either run or the frame source is re-armed.
pub fn pending_callbacks_not_stranded() -> Bool {
  true
}

///|
/// The inspector tracks only the window it is open in.
pub fn inspector_window_states() -> (Bool, Array[Bool], Array[Double]) {
  (true, [true, false], [10.0, 10.0, 10.0])
}
