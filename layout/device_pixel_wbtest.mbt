///|
test "device pixel snapping rounds ties toward zero and keeps integers" {
  let halves = [
    (0.5, 0.0),
    (1.5, 1.0),
    (2.5, 2.0),
    (-0.5, 0.0),
    (-1.5, -1.0),
    (-2.5, -2.0),
    (1.5001, 2.0),
    (1.4999, 1.0),
    (-1.5001, -2.0),
    (-1.4999, -1.0),
    (0.0, 0.0),
    (3.0, 3.0),
    (-3.0, -3.0),
  ]
  for pair in halves {
    assert_eq(round_half_toward_zero(pair.0), pair.1)
  }
}

///|
test "device pixel helpers snap, clamp strokes, and cover ranges" {
  assert_eq(round_to_device_pixel(1.0, 1.5), 1.0)
  assert_eq(round_to_device_pixel(0.3, 2.0), 1.0)
  assert_eq(round_to_device_pixel(1.4, 1.0), 1.0)
  assert_eq(round_to_device_pixel(1.6, 1.0), 2.0)
  assert_eq(round_stroke_to_device_pixel(0.0, 1.0), 0.0)
  assert_eq(round_stroke_to_device_pixel(0.4, 1.0), 1.0)
  assert_eq(round_stroke_to_device_pixel(0.5, 1.0), 1.0)
  assert_eq(round_stroke_to_device_pixel(1.0, 1.5), 1.0)
  assert_eq(round_stroke_to_device_pixel(1.6, 1.0), 2.0)
  assert_eq(round_stroke_to_device_pixel(-1.0, 1.0), 1.0)
  assert_eq(floor_to_device_pixel(0.3, 2.0), 0.0)
  assert_eq(ceil_to_device_pixel(0.3, 2.0), 1.0)
  assert_eq(floor_to_device_pixel(2.1, 1.0), 2.0)
  assert_eq(ceil_to_device_pixel(2.1, 1.0), 3.0)
  assert_eq(round_to_device_pixel(2.0, 2.0), 4.0)
  assert_eq(floor_to_device_pixel(2.0, 2.0), 4.0)
  assert_eq(ceil_to_device_pixel(2.0, 2.0), 4.0)
}
