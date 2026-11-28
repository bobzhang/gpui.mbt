///|
test "headless example increments and delivers its notification" {
  let app = match @core.App::new() {
    Ok(app) => app
    Err(_) => fail("headless app allocation should succeed")
  }
  assert_true(app.start() is Ok(_))
  let entity = match app.create_entity(0) {
    Ok(entity) => entity
    Err(_) => fail("running app should create an entity")
  }
  let seen = Ref(false)
  let subscriber = match app.create_entity(()) {
    Ok(observer) =>
      match
        app.update(observer, context => {
          match
            context.subscribe(entity, _event => {
              seen.val = true
              Ok(())
            }) {
            Ok(_) => Ok(())
            Err(error) => Err(error)
          }
        }) {
        Ok(_) => observer
        Err(_) => fail("observer should subscribe")
      }
    Err(_) => fail("running app should create an observer")
  }

  assert_true(@headless.increment(app, entity) is Ok(_))
  assert_true(app.read(entity, value => value) is Ok(1))
  assert_true(!seen.val)
  assert_true(app.run_ready(16) is Ok(1))
  assert_true(seen.val)
  assert_true(app.destroy_entity(subscriber) is Ok(_))
  assert_true(app.run_ready(16) is Ok(1))
}

///|
struct HeadlessWindowView {
  app : @core.App
  counter : @core.Entity[Int32]
}

///|
fn headless_test_error(
  operation : String,
  message : String,
) -> @diagnostics.FrameworkError {
  @diagnostics.FrameworkError::new(
    @diagnostics.InvalidInput,
    operation,
    subsystem="headless-test",
    backend="scripted",
    message~,
  )
}

///|
fn build_counter_snapshot(
  metrics : @app.WindowMetrics,
  count : Int32,
) -> Result[@scene.SceneSnapshot, @diagnostics.FrameworkError] {
  let viewport = match @primitives.Size::new(metrics.width, metrics.height) {
    Ok(size) => size
    Err(_) =>
      return Err(
        headless_test_error("build_counter_snapshot", "invalid viewport"),
      )
  }
  let rect = match metrics.logical_rect() {
    Ok(rect) => rect
    Err(err) => return Err(err)
  }
  let accent = match @primitives.Color::rgba(32, 96, 200, 255) {
    Ok(color) => color
    Err(_) =>
      return Err(headless_test_error("build_counter_snapshot", "invalid color"))
  }
  let width = 80.0 + count.to_double() * 20.0
  let item_dim_w = match @layout.Dimension::points(width) {
    Ok(dim) => dim
    Err(_) =>
      return Err(headless_test_error("build_counter_snapshot", "invalid width"))
  }
  let item_dim_h = match @layout.Dimension::points(36.0) {
    Ok(dim) => dim
    Err(_) =>
      return Err(
        headless_test_error("build_counter_snapshot", "invalid height"),
      )
  }
  let item_size = match @primitives.Size::new(width, 36.0) {
    Ok(size) => size
    Err(_) =>
      return Err(
        headless_test_error("build_counter_snapshot", "invalid item size"),
      )
  }
  let root = @element.Element::root(
    1UL,
    @layout.FlexTreeStyle::new(@layout.FlowDirection::column()),
  ).with_child(
    @element.Element::new(
      @layout.FlexItem::new(2UL, item_dim_w, item_dim_h, item_size),
    )
    .with_focusable(true)
    .with_background(Some(accent)),
  )
  let prepainted = match root.request_layout(viewport) {
    Ok(requested) =>
      match requested.prepaint() {
        Ok(prep) => prep
        Err(_) =>
          return Err(
            headless_test_error("build_counter_snapshot", "prepaint failed"),
          )
      }
    Err(_) =>
      return Err(headless_test_error("build_counter_snapshot", "layout failed"))
  }
  let tree_snapshot = match prepainted.paint_snapshot(metrics.scale) {
    Ok(snap) => snap
    Err(_) =>
      return Err(
        headless_test_error("build_counter_snapshot", "paint snapshot failed"),
      )
  }
  let builder = match @scene.SceneBuilder::new(rect, metrics.scale) {
    Ok(b) => b
    Err(_) =>
      return Err(
        headless_test_error("build_counter_snapshot", "builder init failed"),
      )
  }
  match builder.push_items(tree_snapshot.items()) {
    Ok(_) => ()
    Err(_) =>
      return Err(
        headless_test_error("build_counter_snapshot", "push_items failed"),
      )
  }
  match builder.snapshot() {
    Ok(snapshot) => Ok(snapshot)
    Err(_) =>
      Err(
        headless_test_error("build_counter_snapshot", "builder snapshot failed"),
      )
  }
}

///|
impl @app.WindowView for HeadlessWindowView with fn handle_event(
  self,
  event,
  _metrics,
) -> Result[@app.EventOutcome, @diagnostics.FrameworkError] {
  match event.kind() {
    @platform.CloseRequested => Ok(@app.EventOutcome::close())
    @platform.Input(@primitives.KeyPressed(key=@primitives.Enter, ..)) =>
      match @headless.increment(self.app, self.counter) {
        Ok(_) => Ok(@app.EventOutcome::repaint())
        Err(err) => Err(err)
      }
    _ => Ok(@app.EventOutcome::none())
  }
}

///|
impl @app.WindowView for HeadlessWindowView with fn scene(self, metrics) -> Result[
  @scene.SceneSnapshot,
  @diagnostics.FrameworkError,
] {
  let count = match self.app.read(self.counter, value => value) {
    Ok(v) => v
    Err(err) => return Err(err)
  }
  build_counter_snapshot(metrics, count)
}

///|
impl @app.WindowView for HeadlessWindowView with fn after_present(
  _self,
  _metrics,
) -> Result[@app.EventOutcome, @diagnostics.FrameworkError] {
  Ok(@app.EventOutcome::none())
}

///|
impl @app.WindowView for HeadlessWindowView with fn on_idle(_self, _metrics) -> Result[
  @app.EventOutcome,
  @diagnostics.FrameworkError,
] {
  Ok(@app.EventOutcome::none())
}

///|
test "headless UI layout, element input dispatch, scene snapshot, and WindowView" {
  let app = match @core.App::new() {
    Ok(app) => app
    Err(_) => fail("app init failed")
  }
  assert_true(app.start() is Ok(_))
  let counter = match app.create_entity((0 : Int32)) {
    Ok(entity) => entity
    Err(_) => fail("entity init failed")
  }

  // Direct Element -> Prepainted -> ElementTree input dispatch -> SceneSnapshot check
  let size = match @primitives.Size::new(320.0, 200.0) {
    Ok(s) => s
    Err(_) => fail("size failed")
  }
  let dim_w = match @layout.Dimension::points(120.0) {
    Ok(d) => d
    Err(_) => fail("dim_w failed")
  }
  let dim_h = match @layout.Dimension::points(36.0) {
    Ok(d) => d
    Err(_) => fail("dim_h failed")
  }
  let leaf_size = match @primitives.Size::new(120.0, 36.0) {
    Ok(s) => s
    Err(_) => fail("leaf_size failed")
  }
  let bg = match @primitives.Color::rgba(32, 96, 200, 255) {
    Ok(c) => c
    Err(_) => fail("color failed")
  }
  let prepainted = match
    @element.Element::root(
      1UL,
      @layout.FlexTreeStyle::new(@layout.FlowDirection::column()),
    )
    .with_child(
      @element.Element::new(@layout.FlexItem::new(2UL, dim_w, dim_h, leaf_size))
      .with_focusable(true)
      .with_background(Some(bg)),
    )
    .request_layout(size) {
    Ok(req) =>
      match req.prepaint() {
        Ok(prep) => prep
        Err(_) => fail("prepaint failed")
      }
    Err(_) => fail("request_layout failed")
  }
  let focused_tree = match prepainted.tree().with_focus(2UL) {
    Ok(tree) => tree
    Err(_) => fail("with_focus failed")
  }
  let seen_targets : Array[UInt64] = []
  let dispatch = focused_tree.dispatch_input_with(
    @primitives.KeyPressed(
      key=@primitives.Enter,
      modifiers=@primitives.Modifiers::none(),
      repeat=false,
    ),
    fn(ctx, _ev) {
      if ctx.phase() == @element.Bubble && ctx.current_target() == ctx.target() {
        seen_targets.push(ctx.target())
      }
      Ok(())
    },
  )
  assert_true(dispatch is Ok(_))
  assert_eq(seen_targets, [2UL])

  let snap = match prepainted.paint_snapshot(1.0) {
    Ok(s) => s
    Err(_) => fail("paint_snapshot failed")
  }
  assert_eq(snap.schema_version(), @scene.SCENE_SNAPSHOT_SCHEMA_VERSION)
  assert_eq(snap.items().length(), 1)

  // End-to-end WindowView loop via ScriptedBackend
  let backend = match @testing.ScriptedBackend::new(320.0, 200.0, 1.0) {
    Ok(b) => b
    Err(_) => fail("scripted backend failed")
  }
  backend.set_destroy_emits_destroyed(true)
  assert_true(
    backend.enqueue(
      @platform.Input(
        @primitives.KeyPressed(
          key=@primitives.Enter,
          modifiers=@primitives.Modifiers::none(),
          repeat=false,
        ),
      ),
      1.0,
    )
    is Ok(_),
  )
  assert_true(backend.enqueue(@platform.CloseRequested, 1.0) is Ok(_))
  let view : HeadlessWindowView = { app, counter, }
  let outcome = match
    @app.run_window(
      backend,
      backend.window(),
      view,
      timeout_ms=0,
      max_ticks=Some(8),
      present_on_start=true,
    ) {
    Ok(o) => o
    Err(_) => fail("run_window failed")
  }
  assert_true(outcome.reason() == @app.RunStopReason::Destroyed)
  assert_true(app.read(counter, v => v) is Ok(1))
  assert_eq(backend.present_count(), 2)
}
