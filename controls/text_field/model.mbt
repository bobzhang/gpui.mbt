///|
/// Errors returned by the bounded, single-line text field model.
#derive(Eq)
pub(all) enum TextFieldError {
  InvalidFontSize
  InvalidBounds
  MalformedText
  ForbiddenInput
  TextTooLarge
  UnsupportedLayout
  InvalidSelection
  MeasurementFailed
  AdmissionFailed
  HitTestFailed
  InvalidHitResult
  RevisionExhausted
  CompositionActive
  NoComposition
}

///|
pub extend TextFieldError with Eq::{not_equal, equal}

///|
/// A prepared field has passed portable geometry checks and native raster
/// admission. The clipboard owner may install the candidate only after a cut
/// write succeeds.
pub enum TextFieldAction {
  Copy(String)
  Cut(text~ : String, candidate~ : TextField)
  Paste
  Submit
  Blur
}

///|
/// Immutable bounded editing state. Text offsets and cursor stops are UTF-16
/// code-unit offsets supplied by the matching text measurement.
pub struct TextField {
  priv id : UInt64
  priv bounds : @primitives.Rect
  priv font_size : Double
  priv document : @text.TextDocument
  priv measurement : @text_layout.TextMeasurement
  priv focused : Bool
  priv scroll_offset : Double
  priv revision : Int32
  priv history : FieldHistory
  priv composition : FieldComposition?
  /// Anchor of an in-progress pointer drag. `None` means no drag is active;
  /// pointer movement only extends the selection while this is set.
  priv drag_anchor : Int32?
}

///|
const MAX_FIELD_UTF8_BYTES : Int32 = 4096

///|
const MAX_FIELD_FONT_SIZE : Double = 32.0

///|
const MAX_FIELD_WIDTH : Double = 2048.0

///|
const MAX_FIELD_HEIGHT : Double = 128.0

///|
const FIELD_PADDING : Double = 4.0

///|
fn bump_field_revision(revision : Int32) -> Result[Int32, TextFieldError] {
  if revision < 0 || revision >= @int.MAX_VALUE {
    Err(RevisionExhausted)
  } else {
    Ok(revision + 1)
  }
}

///|
test "bounded revision rejects exhaustion" {
  assert_true(bump_field_revision(@int.MAX_VALUE) is Err(RevisionExhausted))
}

///|
fn field_without_action(
  value : Result[TextField, TextFieldError],
) -> Result[(TextField, TextFieldAction?), TextFieldError] {
  match value {
    Ok(field) => Ok((field, None))
    Err(error) => Err(error)
  }
}

///|
fn field_changed_selection(
  field : TextField,
  document : @text.TextDocument,
  focused : Bool,
) -> Result[TextField, TextFieldError] {
  let focus_changed = focused != field.focused
  let document_changed = document != field.document
  if !focus_changed && !document_changed {
    return Ok(field)
  }
  let revision = match bump_field_revision(field.revision) {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  let measurement = if document_changed {
    match rebase_field_measurement(field.measurement, document) {
      Ok(value) => value
      Err(error) => return Err(error)
    }
  } else {
    field.measurement
  }
  let base = {
    ..field,
    document,
    measurement,
    focused,
    revision,
    history: field.history.close_group(),
  }
  let scroll_offset = field_scroll_for_head(base, document.selection().head())
  Ok({ ..base, scroll_offset, })
}

///|
/// Close a history run when an accepted no-op boundary changes no visible
/// document state. Advance the revision only when private history state moves,
/// so retained owner snapshots can still detect the boundary.
fn field_close_history_group(
  field : TextField,
) -> Result[TextField, TextFieldError] {
  match field.history.open_group {
    None => Ok(field)
    Some(_) => {
      let revision = match bump_field_revision(field.revision) {
        Ok(value) => value
        Err(error) => return Err(error)
      }
      Ok({ ..field, revision, history: field.history.close_group(), })
    }
  }
}

///|
/// Construct a field after validating its initial text and synchronous layout
/// admission. Measurement callbacks must return a copied snapshot for the
/// exact requested document.
pub fn TextField::new(
  id : UInt64,
  bounds : @primitives.Rect,
  font_size : Double,
  document : @text.TextDocument,
  measure : (@text.TextDocument) -> Result[
    @text_layout.TextMeasurement,
    TextFieldError,
  ],
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    TextFieldError,
  ],
) -> Result[TextField, TextFieldError] {
  if !finite_field_metric(font_size) ||
    font_size <= 0.0 ||
    font_size > MAX_FIELD_FONT_SIZE {
    return Err(InvalidFontSize)
  }
  let content = field_content_bounds(bounds)
  if rect_width(content) < 1.0 || rect_height(content) < font_size {
    return Err(InvalidBounds)
  }
  match validate_field_text(document) {
    Ok(_) => ()
    Err(error) => return Err(error)
  }
  let measurement = match measure(document) {
    Ok(value) => value
    Err(_) => return Err(MeasurementFailed)
  }
  match
    validate_field_measurement(
      document,
      measurement,
      true,
      rect_height(content),
    ) {
    Ok(_) => ()
    Err(error) => return Err(error)
  }
  match admit(document, measurement) {
    Ok(_) => ()
    Err(_) => return Err(AdmissionFailed)
  }
  let provisional : TextField = {
    id,
    bounds,
    font_size,
    document,
    measurement,
    focused: false,
    scroll_offset: 0.0,
    revision: 0,
    history: FieldHistory::empty(),
    composition: None,
    drag_anchor: None,
  }
  Ok({
    ..provisional,
    scroll_offset: field_scroll_for_head(
      provisional,
      document.selection().head(),
    ),
  })
}

///|
/// Install only fully validated, currently admitted document geometry. Both
/// editing and history restoration use this same checked preparation boundary.
fn prepare_field_document(
  field : TextField,
  document : @text.TextDocument,
  measurement : @text_layout.TextMeasurement,
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    TextFieldError,
  ],
) -> Result[TextField, TextFieldError] {
  match validate_field_text(document) {
    Ok(_) => ()
    Err(error) => return Err(error)
  }
  match
    validate_field_measurement(
      document,
      measurement,
      true,
      rect_height(field_content_bounds(field.bounds)),
    ) {
    Ok(_) => ()
    Err(error) => return Err(error)
  }
  let revision = match bump_field_revision(field.revision) {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  match admit(document, measurement) {
    Ok(_) => ()
    Err(_) => return Err(AdmissionFailed)
  }
  let candidate = { ..field, document, measurement, revision, }
  Ok({
    ..candidate,
    scroll_offset: field_scroll_for_head(candidate, document.selection().head()),
  })
}

///|
fn prepare_field_replacement(
  field : TextField,
  range : @text.TextRange,
  replacement : String,
  group_kind : FieldHistoryGroupKind?,
  measure : (@text.TextDocument) -> Result[
    @text_layout.TextMeasurement,
    TextFieldError,
  ],
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    TextFieldError,
  ],
) -> Result[TextField, TextFieldError] {
  let replacement_document = match @text.TextDocument::new(replacement) {
    Ok(value) => value
    Err(@text.MalformedUtf16) => return Err(MalformedText)
    Err(_) => return Err(InvalidSelection)
  }
  match validate_field_text(replacement_document) {
    Ok(_) => ()
    Err(error) => return Err(error)
  }
  let removed_text = match field.document.slice(range) {
    Ok(value) => value
    Err(_) => return Err(InvalidSelection)
  }
  let removed_document = match @text.TextDocument::new(removed_text) {
    Ok(value) => value
    Err(_) => return Err(InvalidSelection)
  }
  let old_bytes = match field.document.utf8_length() {
    Ok(value) => value
    Err(_) => return Err(TextTooLarge)
  }
  let removed_bytes = match removed_document.utf8_length() {
    Ok(value) => value
    Err(_) => return Err(InvalidSelection)
  }
  let inserted_bytes = match replacement_document.utf8_length() {
    Ok(value) => value
    Err(_) => return Err(TextTooLarge)
  }
  if removed_bytes > old_bytes ||
    inserted_bytes > MAX_FIELD_UTF8_BYTES ||
    old_bytes - removed_bytes > MAX_FIELD_UTF8_BYTES - inserted_bytes {
    return Err(TextTooLarge)
  }
  let intermediate = match field.document.replace(range, replacement) {
    Ok(value) => value
    Err(@text.MalformedUtf16) => return Err(MalformedText)
    Err(_) => return Err(InvalidSelection)
  }
  if intermediate == field.document {
    return field_close_history_group(field)
  }
  match validate_field_text(intermediate) {
    Ok(_) => ()
    Err(error) => return Err(error)
  }
  let measurement = match measure(intermediate) {
    Ok(value) => value
    Err(_) => return Err(MeasurementFailed)
  }
  match
    validate_field_measurement(
      intermediate,
      measurement,
      false,
      rect_height(field_content_bounds(field.bounds)),
    ) {
    Ok(_) => ()
    Err(error) => return Err(error)
  }
  let desired_head = range.start() + replacement.length()
  let final_head = first_stop_at_or_after(
    field_stops(measurement),
    desired_head,
  )
  let final_document = match
    intermediate.with_selection(
      @text.TextSelection::new(final_head, final_head).unwrap(),
    ) {
    Ok(value) => value
    Err(_) => return Err(InvalidSelection)
  }
  let final_measurement = if final_document == intermediate {
    measurement
  } else {
    match rebase_field_measurement(measurement, final_document) {
      Ok(value) => value
      Err(error) => return Err(error)
    }
  }
  let candidate = match
    prepare_field_document(field, final_document, final_measurement, admit) {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  let history = match group_kind {
    Some(kind) if final_head == desired_head =>
      match field.history.record_group(field.document, final_document, kind) {
        Ok(value) => value
        Err(error) => return Err(error)
      }
    _ =>
      match field.history.record(field.document, final_document) {
        Ok(value) => value
        Err(error) => return Err(error)
      }
  }
  Ok({ ..candidate, history, })
}

///|
/// Replace the current selection with one complete committed or pasted string.
/// The whole candidate is validated and admitted before a new value is returned.
pub fn TextField::replace_selection(
  self : TextField,
  replacement : String,
  measure : (@text.TextDocument) -> Result[
    @text_layout.TextMeasurement,
    TextFieldError,
  ],
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    TextFieldError,
  ],
) -> Result[TextField, TextFieldError] {
  if !self.focused {
    return Ok(self)
  }
  if self.is_composing() {
    return Err(CompositionActive)
  }
  prepare_field_replacement(
    self,
    self.document.selection().normalized_range(),
    replacement,
    None,
    measure,
    admit,
  )
}

///|
/// Whether a previous content edit is retained. Availability is independent of
/// focus; undo itself is a no-op while the field is unfocused.
pub fn TextField::can_undo(self : TextField) -> Bool {
  self.history.can_undo()
}

///|
/// Whether an undone edit is retained for restoring its original post-edit
/// directional selection, unaffected by later selection-only navigation.
pub fn TextField::can_redo(self : TextField) -> Bool {
  self.history.can_redo()
}

///|
fn restore_field_history(
  field : TextField,
  document : @text.TextDocument,
  measure : (@text.TextDocument) -> Result[
    @text_layout.TextMeasurement,
    TextFieldError,
  ],
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    TextFieldError,
  ],
) -> Result[TextField, TextFieldError] {
  match validate_field_text(document) {
    Ok(_) => ()
    Err(error) => return Err(error)
  }
  let measurement = match measure(document) {
    Ok(value) => value
    Err(_) => return Err(MeasurementFailed)
  }
  prepare_field_document(field, document, measurement, admit)
}

///|
/// Restore a retained edit's pre-edit document and selection using current
/// style, bounds and focus. The whole value and history survive any failure.
pub fn TextField::undo(
  self : TextField,
  measure : (@text.TextDocument) -> Result[
    @text_layout.TextMeasurement,
    TextFieldError,
  ],
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    TextFieldError,
  ],
) -> Result[TextField, TextFieldError] {
  if !self.focused {
    return Ok(self)
  }
  if self.is_composing() {
    return Err(CompositionActive)
  }
  let entry = match self.history.undo_entry() {
    Some(value) => value
    None => return Ok(self)
  }
  let candidate = match
    restore_field_history(self, entry.before, measure, admit) {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  Ok({ ..candidate, history: self.history.move_undo(), })
}

///|
/// Restore the original successful edit's post-edit document and selection.
/// Selection-only navigation does not change the retained redo endpoint.
pub fn TextField::redo(
  self : TextField,
  measure : (@text.TextDocument) -> Result[
    @text_layout.TextMeasurement,
    TextFieldError,
  ],
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    TextFieldError,
  ],
) -> Result[TextField, TextFieldError] {
  if !self.focused {
    return Ok(self)
  }
  if self.is_composing() {
    return Err(CompositionActive)
  }
  let entry = match self.history.redo_entry() {
    Some(value) => value
    None => return Ok(self)
  }
  let candidate = match
    restore_field_history(self, entry.after, measure, admit) {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  Ok({ ..candidate, history: self.history.move_redo(), })
}

///|
/// Change logical focus. Focus loss cancels an active composition and restores
/// its originally admitted document, directional selection and history. Font
/// style is immutable and bounds changes validate the saved original geometry.
/// Native owners should disarm their input target before installing a blur.
pub fn TextField::with_focus(
  self : TextField,
  focused : Bool,
) -> Result[TextField, TextFieldError] {
  let result = if focused {
    field_changed_selection(self, self.document, true)
  } else {
    blur_field_composition(self)
  }
  match result {
    Err(error) => Err(error)
    // A drag never survives a focus transition, including a synthetic refocus.
    Ok(value) => Ok({ ..value, drag_anchor: None, })
  }
}

///|
/// Return a copy with new viewport bounds and a scroll offset that still keeps
/// its active head caret visible.
pub fn TextField::with_bounds(
  self : TextField,
  bounds : @primitives.Rect,
) -> Result[TextField, TextFieldError] {
  if bounds == self.bounds {
    return Ok(self)
  }
  let content = field_content_bounds(bounds)
  let (_, run_bounds) = match field_run_geometry(self.measurement) {
    Ok(value) => value
    Err(_) => return Err(UnsupportedLayout)
  }
  if rect_width(content) < 1.0 ||
    rect_height(content) < self.font_size ||
    rect_height(run_bounds) > rect_height(content) {
    return Err(InvalidBounds)
  }
  // A resized composition must keep its original restoration snapshot valid.
  // Style has no mutating API, and content edits are blocked until resolution.
  match self.composition {
    Some(state) =>
      match
        validate_field_measurement(
          state.original,
          state.measurement,
          true,
          rect_height(content),
        ) {
        Ok(_) => ()
        Err(error) => return Err(error)
      }
    None => ()
  }
  let revision = match bump_field_revision(self.revision) {
    Ok(value) => value
    Err(error) => return Err(error)
  }
  let base = { ..self, bounds, revision, }
  Ok({
    ..base,
    scroll_offset: field_scroll_for_head(base, self.document.selection().head()),
  })
}

///|
/// Handle one platform-neutral event. Text insertion is driven exclusively by
/// TextInput. A cut returns an admitted candidate in its action; the old field
/// remains unchanged until the owner confirms its clipboard write succeeded.
pub fn TextField::handle_input(
  self : TextField,
  event : @primitives.InputEvent,
  measure : (@text.TextDocument) -> Result[
    @text_layout.TextMeasurement,
    TextFieldError,
  ],
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    TextFieldError,
  ],
  hit_test : (@text.TextDocument, @primitives.Point) -> Result[
    @text_layout.TextHit,
    TextFieldError,
  ],
) -> Result[(TextField, TextFieldAction?), TextFieldError] {
  // Generic input has no composition ownership/commit semantics. Require the
  // owner to resolve it explicitly before editing or moving a selection.
  if self.is_composing() {
    match event {
      @primitives.TextInput(..)
      | @primitives.KeyPressed(..)
      | @primitives.PointerButtonPressed(..)
      | @primitives.PointerButtonMultiClick(..) => return Err(CompositionActive)
      _ => ()
    }
  }
  match event {
    @primitives.TextInput(text~) => {
      if !self.focused || text.length() == 0 {
        return Ok((self, None))
      }
      match
        prepare_field_replacement(
          self,
          self.document.selection().normalized_range(),
          text,
          Some(Typing),
          measure,
          admit,
        ) {
        Ok(candidate) => Ok((candidate, None))
        Err(error) => Err(error)
      }
    }
    @primitives.KeyPressed(key~, modifiers~, repeat=_) => {
      if !self.focused {
        return Ok((self, None))
      }
      // Option-only word editing (macOS); Ctrl-only is handled in the
      // shortcut branch below so Ctrl+A/C/V/X keep their meaning.
      if modifiers.alt() && !modifiers.control() && !modifiers.meta() {
        match key {
          @primitives.ArrowLeft =>
            return field_without_action(
              selection_word_left(self, modifiers.shift()),
            )
          @primitives.ArrowRight =>
            return field_without_action(
              selection_word_right(self, modifiers.shift()),
            )
          @primitives.Backspace =>
            return field_without_action(
              delete_word_field_selection(self, true, measure, admit),
            )
          @primitives.Delete =>
            return field_without_action(
              delete_word_field_selection(self, false, measure, admit),
            )
          _ => ()
        }
      }
      if modifiers.control() || modifiers.meta() {
        if modifiers.alt() {
          return Ok((self, None))
        }
        if is_field_shortcut(key, "a") {
          return field_without_action(
            field_selection_at(self, 0, self.document.utf16_length(), true),
          )
        }
        if is_field_shortcut(key, "z") {
          return field_without_action(
            if modifiers.shift() {
              self.redo(measure, admit)
            } else {
              self.undo(measure, admit)
            },
          )
        }
        if modifiers.control() && is_field_shortcut(key, "y") {
          return field_without_action(self.redo(measure, admit))
        }
        if is_field_shortcut(key, "c") {
          return Ok((self, Some(Copy(self.document.selected_text()))))
        }
        if is_field_shortcut(key, "x") {
          let selection = self.document.selection()
          if selection.is_collapsed() {
            return Ok((self, None))
          }
          let selected_text = self.document.selected_text()
          let candidate = match
            prepare_field_replacement(
              self,
              selection.normalized_range(),
              "",
              None,
              measure,
              admit,
            ) {
            Ok(value) => value
            Err(error) => return Err(error)
          }
          return Ok((self, Some(Cut(text=selected_text, candidate~))))
        }
        if is_field_shortcut(key, "v") {
          return Ok((self, Some(Paste)))
        }
        if modifiers.control() && !modifiers.alt() {
          match key {
            @primitives.ArrowLeft =>
              return field_without_action(
                selection_word_left(self, modifiers.shift()),
              )
            @primitives.ArrowRight =>
              return field_without_action(
                selection_word_right(self, modifiers.shift()),
              )
            @primitives.Backspace =>
              return field_without_action(
                delete_word_field_selection(self, true, measure, admit),
              )
            @primitives.Delete =>
              return field_without_action(
                delete_word_field_selection(self, false, measure, admit),
              )
            _ => ()
          }
        }
        return Ok((self, None))
      }
      match key {
        @primitives.ArrowLeft =>
          field_without_action(selection_left(self, modifiers.shift()))
        @primitives.ArrowRight =>
          field_without_action(selection_right(self, modifiers.shift()))
        @primitives.Home =>
          field_without_action(selection_home(self, modifiers.shift()))
        @primitives.End =>
          field_without_action(selection_end(self, modifiers.shift()))
        @primitives.Backspace =>
          field_without_action(
            delete_field_selection(self, true, measure, admit),
          )
        @primitives.Delete =>
          field_without_action(
            delete_field_selection(self, false, measure, admit),
          )
        @primitives.Enter => Ok((self, Some(Submit)))
        @primitives.Escape => Ok((self, Some(Blur)))
        _ => Ok((self, None))
      }
    }
    @primitives.PointerButtonPressed(
      position~,
      button=@primitives.Primary,
      modifiers~,
    ) => {
      let clicked = match
        handle_field_click(self, position, modifiers, hit_test) {
        Ok(value) => value
        Err(error) => return Err(error)
      }
      // A press inside a focused field starts a drag; a release ends it. Hover
      // moves without an anchor never change the selection, and an unfocused
      // field never accepts a drag.
      let anchor = if self.focused && self.bounds.contains(position) {
        Some(clicked.selection().anchor())
      } else {
        None
      }
      Ok(({ ..clicked, drag_anchor: anchor, }, None))
    }
    @primitives.PointerButtonMultiClick(
      position~,
      button=@primitives.Primary,
      modifiers~,
      click_count~,
    ) => {
      if !self.focused {
        return Ok((self, None))
      }
      let head = match field_head_at_position(self, position, hit_test) {
        Ok(value) => value
        Err(error) => return Err(error)
      }
      let (start, end) = if click_count >= 3 {
        (0, self.document.utf16_length())
      } else {
        field_word_range_at(self, head)
      }
      let selection = self.document.selection()
      let (anchor, next_head) = if modifiers.shift() &&
        !selection.is_collapsed() {
        if head < selection.anchor() {
          (selection.anchor(), start)
        } else {
          (selection.anchor(), end)
        }
      } else {
        (start, end)
      }
      let candidate = match field_selection_at(self, anchor, next_head, true) {
        Ok(value) => value
        Err(error) => return Err(error)
      }
      Ok(({ ..candidate, drag_anchor: Some(anchor), }, None))
    }
    @primitives.PointerMoved(position~) =>
      field_without_action(handle_field_drag(self, position, hit_test))
    @primitives.PointerButtonReleased(button=@primitives.Primary, ..) =>
      if self.drag_anchor is Some(_) {
        Ok(({ ..self, drag_anchor: None, }, None))
      } else {
        Ok((self, None))
      }
    @primitives.Scroll(position~, delta~, modifiers=_) => {
      if !self.focused || !self.bounds.contains(position) || delta.x() == 0.0 {
        return Ok((self, None))
      }
      let requested_scroll = clamp_field_scroll(
        self,
        self.scroll_offset + delta.x(),
      )
      let scroll = field_scroll_for_head(
        { ..self, scroll_offset: requested_scroll, },
        self.document.selection().head(),
      )
      if scroll == self.scroll_offset {
        return Ok((self, None))
      }
      let revision = match bump_field_revision(self.revision) {
        Ok(value) => value
        Err(error) => return Err(error)
      }
      Ok(({ ..self, scroll_offset: scroll, revision, }, None))
    }
    _ => Ok((self, None))
  }
}

///|
pub fn TextField::id(self : TextField) -> UInt64 {
  self.id
}

///|
pub fn TextField::bounds(self : TextField) -> @primitives.Rect {
  self.bounds
}

///|
pub fn TextField::content_bounds(self : TextField) -> @primitives.Rect {
  field_content_bounds(self.bounds)
}

///|
pub fn TextField::font_size(self : TextField) -> Double {
  self.font_size
}

///|
pub fn TextField::document(self : TextField) -> @text.TextDocument {
  self.document
}

///|
pub fn TextField::measurement(self : TextField) -> @text_layout.TextMeasurement {
  self.measurement
}

///|
pub fn TextField::selection(self : TextField) -> @text.TextSelection {
  self.document.selection()
}

///|
pub fn TextField::selected_text(self : TextField) -> String {
  self.document.selected_text()
}

///|
pub fn TextField::is_focused(self : TextField) -> Bool {
  self.focused
}

///|
pub fn TextField::scroll_offset(self : TextField) -> Double {
  self.scroll_offset
}

///|
pub fn TextField::revision(self : TextField) -> Int32 {
  self.revision
}
