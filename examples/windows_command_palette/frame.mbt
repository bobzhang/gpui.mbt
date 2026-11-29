///|
struct PendingFrame {
  presentation : Int32
  open_epoch : Int32
  query : String
  visible_count : Int32
  active_id : String?
  width : Double
  height : Double
  scale : Double
}

///|
/// Everything coupled to the exact SceneSnapshot passed to present. A Busy
/// result keeps this immutable prepared value intact for a retry.
struct PreparedPaletteFrame {
  scene : @scene.SceneSnapshot
  frame : PendingFrame
  field_text : String
  committed_text : String
  composing : Bool
  selection_anchor : Int32
  selection_head : Int32
  owner : PaletteNativeOwner?
  focus_owner : @element.FocusOwner?
  actions : Int32
  dirty : Bool
  previous_pending : PendingFrame?
  width : Double
  height : Double
  scale : Double
}

///|
struct WindowPaletteInput {
  consumed : Bool
  effect : @palette.PaletteEffect
}

///|
fn pending_frame(
  fixture : PaletteFixture,
  presentation : Int32,
  width : Double,
  height : Double,
  scale : Double,
) -> PendingFrame {
  let palette = fixture.palette
  {
    presentation,
    open_epoch: palette.open_epoch(),
    query: palette.picker().query(),
    visible_count: palette.semantics().options.length(),
    active_id: match palette.picker().active_command() {
      Some(value) => Some(value.id())
      None => None
    },
    width,
    height,
    scale,
  }
}

///|
/// Do not submit a second scene until the completion event for the first
/// accepted scene has been consumed and its retained readback has been paired.
fn palette_frame_submission_ready(
  dirty : Bool,
  pending : PendingFrame?,
) -> Bool {
  dirty && pending is None
}

///|
/// FrameCompleted has no native presentation ID, so the single outstanding
/// application frame is the only safe FIFO identity to consume.
fn palette_take_completed_frame(
  pending : PendingFrame?,
) -> (PendingFrame?, PendingFrame?) {
  (pending, None)
}

///|
/// Keep an earlier pending identity if a caller violates the one-frame gate;
/// never silently attribute its completion/readback to a newer scene.
fn palette_record_accepted_frame(
  pending : PendingFrame?,
  accepted : PendingFrame,
) -> (Bool, PendingFrame?) {
  match pending {
    None => (true, Some(accepted))
    Some(_) => (false, pending)
  }
}

///|
fn palette_readback_line(
  samples : Array[Double],
  frame : PendingFrame,
  event_sequence : Int64,
) -> String {
  readback_line(samples, frame, event_sequence)
}

///|
fn prepare_palette_frame(
  fixture : PaletteFixture,
  scene : @scene.SceneSnapshot,
  presentation : Int32,
  owner : PaletteNativeOwner?,
  dirty : Bool,
  previous_pending : PendingFrame?,
  width : Double,
  height : Double,
  scale : Double,
) -> PreparedPaletteFrame {
  let field = fixture.palette.field()
  {
    scene,
    frame: pending_frame(fixture, presentation, width, height, scale),
    field_text: field.document().text(),
    committed_text: field.committed_document().text(),
    composing: field.is_composing(),
    selection_anchor: field.selection().anchor(),
    selection_head: field.selection().head(),
    owner,
    focus_owner: fixture.tree.val.focus_owner(),
    actions: fixture.actions.val,
    dirty,
    previous_pending,
    width,
    height,
    scale,
  }
}

///|
fn pending_frame_matches(left : PendingFrame, right : PendingFrame) -> Bool {
  left.presentation == right.presentation &&
  left.open_epoch == right.open_epoch &&
  left.query == right.query &&
  left.visible_count == right.visible_count &&
  left.active_id == right.active_id &&
  left.width == right.width &&
  left.height == right.height &&
  left.scale == right.scale
}

///|
fn palette_prepared_frame_matches_current(
  prepared : PreparedPaletteFrame,
  fixture : PaletteFixture,
  owner : PaletteNativeOwner?,
  dirty : Bool,
  pending : PendingFrame?,
  width : Double,
  height : Double,
  scale : Double,
) -> Bool {
  let palette = fixture.palette
  let field = palette.field()
  let active_id = match palette.picker().active_command() {
    Some(value) => Some(value.id())
    None => None
  }
  let owner_matches = match (prepared.owner, owner) {
    (None, None) => true
    (Some(left), Some(right)) =>
      left.owner_generation == right.owner_generation &&
      left.open_epoch == right.open_epoch &&
      left.epoch == right.epoch &&
      left.sequence == right.sequence &&
      (left.composition is Some(_)) == (right.composition is Some(_))
    _ => false
  }
  let prior_pending_matches = match (prepared.previous_pending, pending) {
    (None, None) => true
    (Some(_), None) => true
    (Some(left), Some(right)) => pending_frame_matches(left, right)
    (None, Some(_)) => false
  }
  prepared.dirty == dirty &&
  prepared.frame.open_epoch == palette.open_epoch() &&
  prepared.frame.query == palette.picker().query() &&
  prepared.frame.visible_count == palette.semantics().options.length() &&
  prepared.frame.active_id == active_id &&
  prepared.field_text == field.document().text() &&
  prepared.committed_text == field.committed_document().text() &&
  prepared.composing == field.is_composing() &&
  prepared.selection_anchor == field.selection().anchor() &&
  prepared.selection_head == field.selection().head() &&
  owner_matches &&
  prepared.focus_owner == fixture.tree.val.focus_owner() &&
  prepared.actions == fixture.actions.val &&
  prior_pending_matches &&
  prepared.width == width &&
  prepared.height == height &&
  prepared.scale == scale
}
