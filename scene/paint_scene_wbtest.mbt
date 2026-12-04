///|
test "paint scene splits layers around native views" {
  let scene = PaintScene::new()
  scene.push_layer()
  scene.insert_quad(0.0)
  scene.insert_native_view(1, 1, 0.0)
  scene.insert_quad(0.0)
  scene.insert_quad(20.0)
  scene.pop_layer()
  scene.finish()
  assert_eq(scene.batch_labels(), ["quads (1)", "native views (1)", "quads (2)"])
}

///|
test "paint scene keeps the first painted native view" {
  let scene = PaintScene::new()
  scene.insert_native_view(1, 1, 0.0)
  scene.insert_native_view(1, 2, 20.0)
  scene.finish()
  assert_eq(scene.native_view_xs(), [0.0])
}
