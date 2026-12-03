///|
fn run(start : Int32, end : Int32, r : Int32) -> @scene.TextColorRun {
  { start, end, color: snapshot_color(r, 0, 0), }
}

///|
fn runs_item(
  text : String,
  runs : Array[@scene.TextColorRun],
) -> Result[@scene.SceneItem, @scene.SnapshotError] {
  @scene.SceneItem::text(
    1,
    snapshot_rect(1.0, 2.0, 60.0, 20.0),
    text,
    14.0,
    snapshot_color(10, 20, 30),
    @scene.AffineTransform::identity(),
    1.0,
    None,
    color_runs=runs,
  )
}

///|
test "color runs are serialized after the font size, only when given" {
  guard runs_item("let x", [run(0, 3, 200), run(4, 5, 100)]) is Ok(item) else {
    fail("runs rejected")
  }
  let viewport = snapshot_rect(0.0, 0.0, 100.0, 50.0)
  guard @scene.SceneSnapshot::new(viewport, 1.0, [], [], [item]) is Ok(snapshot) else {
    fail("snapshot rejected")
  }
  assert_true(
    snapshot
    .canonical_json()
    .contains(
      "\"font_size\":14,\"color_runs\":[{\"start\":0,\"end\":3,\"color\":{\"red\":200,\"green\":0,\"blue\":0,\"alpha\":255}},{\"start\":4,\"end\":5,\"color\":{\"red\":100,\"green\":0,\"blue\":0,\"alpha\":255}}],\"color\":",
    ),
  )
  // Runs may share an end with the next start, and cover all of the text.
  assert_true(runs_item("abc", [run(0, 1, 1), run(1, 3, 2)]) is Ok(_))
  assert_true(runs_item("abc", []) is Ok(_))
}

///|
test "color runs must be sorted, non-empty, inside the text and few" {
  let bad = [
    [run(0, 0, 1)],
    [run(2, 1, 1)],
    [run(0, 4, 1)],
    [run(-1, 1, 1)],
    [run(1, 3, 1), run(0, 1, 1)],
    [run(0, 2, 1), run(1, 3, 1)],
    Array::makei(1025, i => run(i, i + 1, 1)),
  ]
  for runs in bad {
    assert_true(runs_item("abc", runs) is Err(InvalidColorRuns))
  }
  let many = "x".repeat(1024)
  assert_true(
    runs_item(many, Array::makei(1024, i => run(i, i + 1, 1))) is Ok(_),
  )
}

///|
test "the builder passes color runs through" {
  let builder = @scene.SceneBuilder::new(
    snapshot_rect(0.0, 0.0, 100.0, 50.0),
    1.0,
  ).unwrap()
  ignore(
    builder
    .text(
      snapshot_rect(0.0, 0.0, 100.0, 20.0),
      "let",
      14.0,
      snapshot_color(0, 0, 0),
      Left,
      Top,
      24.0,
      20.0,
      None,
      color_runs=[run(0, 3, 9)],
    )
    .unwrap(),
  )
  let items = builder.snapshot().unwrap().items()
  assert_true(
    items
    .iter()
    .any(item => {
      item is @scene.TextItem(color_runs=Some(runs), ..) &&
      runs == [run(0, 3, 9)]
    }),
  )
}
