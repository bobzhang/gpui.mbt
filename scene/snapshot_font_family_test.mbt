///|
/// A text item, and a text run, in a named face.
fn family_items(
  family : String,
) -> Result[Array[@scene.SceneItem], @scene.SnapshotError] {
  let bounds = snapshot_rect(1.0, 2.0, 30.0, 20.0)
  let color = snapshot_color(10, 20, 30)
  let transform = @scene.AffineTransform::identity()
  let text = @scene.SceneItem::text(
    1,
    bounds,
    "a",
    14.0,
    color,
    transform,
    1.0,
    None,
    font_family=family,
  )
  let run = @scene.SceneItem::text_run(
    2,
    bounds,
    @primitives.Point::new(1.0, 2.0).unwrap(),
    "b",
    14.0,
    color,
    transform,
    1.0,
    None,
    font_family=family,
  )
  match (text, run) {
    (Ok(a), Ok(b)) => Ok([a, b])
    (Err(e), _) | (_, Err(e)) => Err(e)
  }
}

///|
test "a text item's font family is serialized only when given" {
  guard family_items("Menlo") is Ok(items) else { fail("family rejected") }
  let viewport = snapshot_rect(0.0, 0.0, 100.0, 50.0)
  guard @scene.SceneSnapshot::new(viewport, 1.0, [], [], items) is Ok(snapshot) else {
    fail("snapshot rejected")
  }
  let json = snapshot.canonical_json()
  assert_true(
    json.contains(
      "\"text\":\"a\",\"font_size\":14,\"font_family\":\"Menlo\",\"color\":",
    ),
  )
  assert_true(
    json.contains(
      "\"text\":\"b\",\"font_size\":14,\"font_family\":\"Menlo\",\"color\":",
    ),
  )
  assert_true(items[0] is @scene.TextItem(font_family=Some("Menlo"), ..))
  // Without a family nothing is added: "bounded text extends v1 without
  // changing mixed scene order" pins that form.
}

///|
test "font families must be named, short and free of control characters" {
  for family in ["", "a\nb", "x\u{7f}", "x".repeat(257), "é".repeat(129)] {
    assert_true(family_items(family) is Err(InvalidFontFamily), msg=family)
  }
  for
    family in [
      "Menlo",
      "SF Mono",
      "x".repeat(256),
      "é".repeat(128),
      "源ノ角ゴシック",
    ] {
    assert_true(family_items(family) is Ok(_), msg=family)
  }
}

///|
test "the builder passes a font family through" {
  let builder = @scene.SceneBuilder::new(
    snapshot_rect(0.0, 0.0, 100.0, 50.0),
    1.0,
  ).unwrap()
  let id = builder
    .text(
      snapshot_rect(0.0, 0.0, 100.0, 20.0),
      "x",
      14.0,
      snapshot_color(0, 0, 0),
      Left,
      Top,
      8.0,
      20.0,
      None,
      font_family="Menlo",
    )
    .unwrap()
  let snapshot = builder.snapshot().unwrap()
  assert_true(
    snapshot
    .items()
    .iter()
    .any(item => {
      item.id() == id && item is @scene.TextItem(font_family=Some("Menlo"), ..)
    }),
  )
}
