///|
struct PaletteFixture {
  palette : @palette.CommandPalette
  tree : Ref[@element.ElementTree]
  measure : (@text.TextDocument) -> Result[
    @text_layout.TextMeasurement,
    @text_field.TextFieldError,
  ]
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    @text_field.TextFieldError,
  ]
  hit : (@text.TextDocument, @primitives.Point) -> Result[
    @text_layout.TextHit,
    @text_field.TextFieldError,
  ]
  actions : Ref[Int32]
  last_action : Ref[String]
  background_presses : Ref[Int32]
  background_releases : Ref[Int32]
  native_begins : Ref[Int32]
  native_updates : Ref[Int32]
  native_cancels : Ref[Int32]
  native_ends : Ref[Int32]
  native_records : Ref[Int32]
  stale_records : Ref[Int32]
  rejected_records : Ref[Int32]
  guarded_presses : Ref[Int32]
  guarded_releases : Ref[Int32]
}

///|
fn palette_fixture() -> PaletteFixture {
  palette_fixture_with_layout(palette_measure, palette_admit, palette_hit)
}

///|
fn palette_fixture_with_layout(
  measure : (@text.TextDocument) -> Result[
    @text_layout.TextMeasurement,
    @text_field.TextFieldError,
  ],
  admit : (@text.TextDocument, @text_layout.TextMeasurement) -> Result[
    Unit,
    @text_field.TextFieldError,
  ],
  hit : (@text.TextDocument, @primitives.Point) -> Result[
    @text_layout.TextHit,
    @text_field.TextFieldError,
  ],
) -> PaletteFixture {
  let bounds = @primitives.Rect::new(24.0, 28.0, 512.0, 44.0).unwrap()
  let field = palette_field_with_layout(bounds, measure, admit).unwrap()
  let viewport = @primitives.Rect::new(0.0, 0.0, 640.0, 480.0).unwrap()
  let background_bounds = @primitives.Rect::new(24.0, 414.0, 360.0, 40.0).unwrap()
  let tree = Ref(
    @element.ElementTree::new([
      @element.ElementNode::new(1, None, viewport).with_pointer_events(false),
      @element.ElementNode::new(9, Some(1), background_bounds).with_focusable(
        true,
      ),
      field.element_node(Some(1)),
    ])
    .unwrap()
    .with_focus(9)
    .unwrap(),
  )
  let actions = Ref(0)
  let last_action = Ref("")
  let commands = []
  let labels = [
    "Open settings", "Go to file", "Disabled command", "日本語設定", "Format document",
    "Find in project", "Open recent file", "Toggle terminal", "Toggle sidebar", "Jump to line",
    "Open command", "Theme: Dark", "About gpui.mbt", "Check for updates", "Close window",
    "Command history",
  ]
  for index = 0; index < labels.length(); index = index + 1 {
    let id = "palette.command.\{index}"
    let label = labels[index]
    let enabled = index != 2
    let metadata = @palette.CommandMetadata::new(id, label, enabled).unwrap()
    let descriptor = @capability.Descriptor::new(
      id,
      label,
      "Bounded Windows command-palette fixture action",
      @capability.Command,
      @capability.Schema::unit(),
      @capability.Schema::unit(),
      @capability.StateChange,
      false,
      @capability.Local,
      None,
      1,
    ).unwrap()
    let binding = @capability.TypedCapability::new(
      descriptor,
      _ => Ok(()),
      _ => Ok(@capability.Value::unit()),
      _ => {
        actions.val += 1
        last_action.val = id
        Ok(())
      },
      () => Ok(()),
      _ => Ok(()),
    ).gui_binding()
    commands.push(@palette.PaletteCommand::new(metadata, binding))
  }
  {
    palette: @palette.CommandPalette::new(field, commands).unwrap(),
    tree,
    measure,
    admit,
    hit,
    actions,
    last_action,
    background_presses: Ref(0),
    background_releases: Ref(0),
    native_begins: Ref(0),
    native_updates: Ref(0),
    native_cancels: Ref(0),
    native_ends: Ref(0),
    native_records: Ref(0),
    stale_records: Ref(0),
    rejected_records: Ref(0),
    guarded_presses: Ref(0),
    guarded_releases: Ref(0),
  }
}

///|
fn palette_label(
  fixture : PaletteFixture,
  id : UInt64,
  label : String,
  x : Double,
  y : Double,
  color : @primitives.Color,
  clip : Int32?,
) -> Result[@scene.SceneItem, @palette.PaletteError] {
  let document = match @text.TextDocument::new(label) {
    Ok(value) => value
    Err(_) => return Err(@palette.InvalidField)
  }
  let measurement = match (fixture.measure)(document) {
    Ok(value) => value
    Err(_) => return Err(@palette.InvalidField)
  }
  match (fixture.admit)(document, measurement) {
    Err(_) => return Err(@palette.InvalidField)
    Ok(_) => ()
  }
  let (origin, bounds) = match
    @text_field.scene_text_run_geometry(measurement) {
    Ok(value) => value
    Err(_) => return Err(@palette.InvalidField)
  }
  match
    @scene.SceneItem::text_run(
      id,
      bounds,
      origin,
      label,
      FIELD_FONT_SIZE,
      color,
      @scene.AffineTransform::new(1.0, 0.0, 0.0, 1.0, x, y).unwrap(),
      1.0,
      clip,
    ) {
    Ok(value) => Ok(value)
    Err(_) => Err(@palette.InvalidField)
  }
}

///|
fn palette_scene(
  fixture : PaletteFixture,
  width : Double,
  height : Double,
  scale : Double,
) -> Result[@scene.SceneSnapshot, @palette.PaletteError] {
  let viewport = match @primitives.Rect::new(0.0, 0.0, width, height) {
    Ok(value) => value
    Err(_) => return Err(@palette.InvalidField)
  }
  let background = @primitives.Color::rgba(24, 28, 36, 255).unwrap()
  let white = @primitives.Color::rgba(238, 242, 248, 255).unwrap()
  let items : Array[@scene.SceneItem] = []
  let clips : Array[@scene.ClipChain] = []
  items.push(
    @scene.SceneItem::quad(
      1,
      viewport,
      background,
      @scene.AffineTransform::identity(),
      1.0,
      None,
    ).unwrap(),
  )
  if fixture.palette.is_open() {
    let panel = @primitives.Rect::new(16.0, 16.0, 544.0, 384.0).unwrap()
    items.push(
      @scene.SceneItem::quad(
        2,
        panel,
        @primitives.Color::rgba(34, 39, 49, 255).unwrap(),
        @scene.AffineTransform::identity(),
        1.0,
        None,
      ).unwrap(),
    )
    let field = fixture.palette.field()
    let (field_clip, field_items) = match field.paint_items(100, 7) {
      Ok(value) => value
      Err(_) => return Err(@palette.InvalidField)
    }
    clips.push(field_clip)
    for item in field_items {
      items.push(item)
    }
    match
      palette_label(fixture, 120, "Search commands", 24.0, 80.0, white, None) {
      Ok(value) => items.push(value)
      Err(error) => return Err(error)
    }
    let picker = fixture.palette.picker()
    let (list_clip, rows) = match
      picker.paint_items(
        200,
        8,
        @primitives.Rect::new(24.0, 100.0, 512.0, 288.0).unwrap(),
        36.0,
        (id, command, position, clip) => {
          let color = if command.is_enabled() {
            white
          } else {
            @primitives.Color::rgba(128, 132, 140, 255).unwrap()
          }
          palette_label(
            fixture,
            id,
            command.label(),
            position.x(),
            position.y(),
            color,
            Some(clip),
          )
        },
      ) {
      Ok(value) => value
      Err(error) => return Err(error)
    }
    clips.push(list_clip)
    for item in rows {
      items.push(item)
    }
    if picker.match_count() == 0 {
      match
        palette_label(
          fixture,
          220,
          "No matching commands",
          32.0,
          110.0,
          white,
          Some(8),
        ) {
        Ok(value) => items.push(value)
        Err(error) => return Err(error)
      }
    }
    match
      palette_label(
        fixture,
        230,
        "Ctrl+K opens  •  arrows navigate  •  Enter selects  •  Esc closes",
        24.0,
        388.0,
        white,
        None,
      ) {
      Ok(value) => items.push(value)
      Err(error) => return Err(error)
    }
  } else {
    let button_bounds = @primitives.Rect::new(24.0, 414.0, 360.0, 40.0).unwrap()
    items.push(
      @scene.SceneItem::quad(
        3,
        button_bounds,
        @primitives.Color::rgba(48, 74, 114, 255).unwrap(),
        @scene.AffineTransform::identity(),
        1.0,
        None,
      ).unwrap(),
    )
    match
      palette_label(
        fixture,
        4,
        "Open command palette (click or Ctrl+K)",
        32.0,
        424.0,
        white,
        None,
      ) {
      Ok(value) => items.push(value)
      Err(error) => return Err(error)
    }
  }
  match
    palette_label(
      fixture,
      240,
      "Actions: \{fixture.actions.val}    Background keys: \{fixture.background_presses.val}",
      24.0,
      462.0,
      white,
      None,
    ) {
    Ok(value) => items.push(value)
    Err(error) => return Err(error)
  }
  match @scene.SceneSnapshot::new(viewport, scale, [], clips, items) {
    Ok(value) => Ok(value)
    Err(_) => Err(@palette.InvalidField)
  }
}

///|
fn palette_owner_json(owner : PaletteNativeOwner?) -> Json {
  match owner {
    None => Json::null()
    Some(value) =>
      {
        "owner_generation": value.owner_generation,
        "palette_open_epoch": value.open_epoch,
        "native_epoch": value.epoch,
        "sequence": value.sequence,
        "composing": value.composition is Some(_),
      }
  }
}

///|
fn palette_state_line(
  fixture : PaletteFixture,
  presentation : Int32,
  width : Double,
  height : Double,
  scale : Double,
  owner : PaletteNativeOwner?,
  experimental_ime : Bool,
) -> String {
  let palette = fixture.palette
  let semantics = palette.semantics()
  let options = semantics.options.map(option => {
    "id": Json(option.id),
    "name": Json(option.name),
    "selected": Json(option.selected),
    "disabled": Json(option.disabled),
    "index": Json(option.index),
  })
  let active_id : Json = match semantics.active_id {
    Some(value) => Json(value)
    None => Json::null()
  }
  let field = palette.field()
  let selection = field.selection()
  let focus_owner : Json = match fixture.tree.val.focused() {
    Some(value) => Json(value.to_int())
    None => Json::null()
  }
  let caret : Json = match windows_palette_caret_rect(palette.field()) {
    Ok(value) =>
      {
        "x": value.left(),
        "y": value.top(),
        "width": value.size().width(),
        "height": value.size().height(),
      }
    Err(_) => Json::null()
  }
  let value : Json = {
    "version": 1,
    "presentation": presentation,
    "open": palette.is_open(),
    "open_epoch": palette.open_epoch(),
    "query": palette.picker().query(),
    "field_text": field.document().text(),
    "committed_text": field.committed_document().text(),
    "composing": field.is_composing(),
    "selection": { "anchor": selection.anchor(), "head": selection.head() },
    "matches": palette.picker().match_count(),
    "active_id": active_id,
    "active_index": palette.picker().active_index(),
    "visible_start": palette.picker().visible_start(),
    "visible_count": semantics.options.length(),
    "actions": fixture.actions.val,
    "last_action": fixture.last_action.val,
    "background_presses": fixture.background_presses.val,
    "background_releases": fixture.background_releases.val,
    "guarded_presses": fixture.guarded_presses.val,
    "guarded_releases": fixture.guarded_releases.val,
    "focus_owner": focus_owner,
    "field_focused": palette.field().is_focused(),
    "caret": caret,
    "experimental_imm32": experimental_ime,
    "native_owner": palette_owner_json(owner),
    "native_counters": {
      "begin": fixture.native_begins.val,
      "update": fixture.native_updates.val,
      "cancel": fixture.native_cancels.val,
      "end": fixture.native_ends.val,
      "records": fixture.native_records.val,
      "stale_records": fixture.stale_records.val,
      "rejected_records": fixture.rejected_records.val,
    },
    "viewport": {
      "logical_width": width,
      "logical_height": height,
      "scale": scale,
      "font_family": FIELD_FONT_FAMILY,
      "font_size": FIELD_FONT_SIZE,
    },
    "semantic": {
      "role": semantics.role,
      "name": semantics.name,
      "search_role": semantics.search_role,
      "search_name": semantics.search_name,
      "search_value": semantics.search_value,
      "search_focused": semantics.search_focused,
      "collection_role": semantics.collection_role,
      "options": options,
    },
  }
  "GPUI_WINDOWS_COMMAND_PALETTE_STATE \{value.stringify()}"
}

///|
fn readback_line(
  samples : Array[Double],
  frame : PendingFrame,
  event_sequence : Int64,
) -> String {
  let pixel_width = (frame.width * frame.scale).to_int()
  let pixel_height = (frame.height * frame.scale).to_int()
  "GPUI_WINDOWS_COMMAND_PALETTE_READBACK {\"presentation\":\{frame.presentation},\"frame_event_sequence\":\{event_sequence},\"viewport\":{\"logical_width\":\{frame.width},\"logical_height\":\{frame.height},\"scale\":\{frame.scale}},\"samples\":[{\"point\":[1,1],\"rgba\":[\{samples[0]},\{samples[1]},\{samples[2]},\{samples[3]}]},{\"point\":[\{pixel_width / 4},\{pixel_height / 3}],\"rgba\":[\{samples[4]},\{samples[5]},\{samples[6]},\{samples[7]}]},{\"point\":[\{pixel_width - 2},\{pixel_height - 2}],\"rgba\":[\{samples[8]},\{samples[9]},\{samples[10]},\{samples[11]}]}]}"
}
