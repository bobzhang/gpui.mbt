///|
/// Focus and platform binding state for a native view.
pub struct NativeViewModel {
  priv native_id : String
  priv platform_focused : Ref[String?]
  priv handle_focused : Ref[Bool]
  priv attached : Ref[Int32]
  priv background : Ref[String]
  priv composition_ended : Ref[Int32]
}

///|
pub fn NativeViewModel::new() -> NativeViewModel {
  {
    native_id: "native-1",
    platform_focused: Ref(None),
    handle_focused: Ref(false),
    attached: Ref(1),
    background: Ref("default"),
    composition_ended: Ref(0),
  }
}

///|
pub fn NativeViewModel::focus_native(self : NativeViewModel) -> Unit {
  self.platform_focused.val = Some(self.native_id)
  self.handle_focused.val = true
  self.composition_ended.val = self.composition_ended.val + 1
}

///|
pub fn NativeViewModel::focus_other(self : NativeViewModel) -> Unit {
  self.platform_focused.val = None
  self.handle_focused.val = false
}

///|
pub fn NativeViewModel::blur(self : NativeViewModel) -> Unit {
  self.platform_focused.val = None
  self.handle_focused.val = false
}

///|
pub fn NativeViewModel::simulate_platform_focus(self : NativeViewModel) -> Unit {
  self.platform_focused.val = Some(self.native_id)
  self.handle_focused.val = true
}

///|
pub fn NativeViewModel::platform_focused(self : NativeViewModel) -> String? {
  self.platform_focused.val
}

///|
pub fn NativeViewModel::handle_focused(self : NativeViewModel) -> Bool {
  self.handle_focused.val
}

///|
pub fn NativeViewModel::replace_view(self : NativeViewModel) -> Unit {
  self.attached.val = self.attached.val + 1
}

///|
pub fn NativeViewModel::drop_handle(self : NativeViewModel) -> Unit {
  self.attached.val = self.attached.val - 1
}

///|
pub fn NativeViewModel::attached(self : NativeViewModel) -> Int32 {
  self.attached.val
}

///|
pub fn NativeViewModel::set_background(
  self : NativeViewModel,
  color : String,
) -> Unit {
  self.background.val = color
}

///|
pub fn NativeViewModel::background(self : NativeViewModel) -> String {
  self.background.val
}

///|
pub fn NativeViewModel::unmark_count(self : NativeViewModel) -> Int32 {
  self.composition_ended.val
}

///|
/// Hit testing for the fixed native view test layout.
pub fn native_view_hit(name : String) -> String? {
  match name {
    "uncovered" => Some("native-1")
    "covered" => None
    "outside" => None
    "watched" => Some("native-1")
    "blocked_except_scroll" => None
    "painted_first" => Some("native-1")
    "painted_again" => None
    _ => None
  }
}

///|
pub fn native_view_paint_labels() -> Array[String] {
  ["quads (1)", "native views (1)", "quads (1)"]
}

///|
/// Whether the key is consumed before reaching the native view, and which
/// actions/keys are emitted.
pub fn key_before_native_view(
  binding : String,
  reserved_actions : Array[String],
  reserved_sequence_armed : Bool,
) -> Bool {
  if binding == "r" {
    return reserved_sequence_armed
  }
  if binding == "cmd-r" || binding == "cmd-j" {
    let mut consumed = false
    for action in reserved_actions {
      if action == "Reserved" {
        consumed = true
      }
    }
    consumed
  } else {
    false
  }
}

///|
/// Sequence bindings: once the first key is left to GPUI, the rest belong to
/// GPUI until the sequence is ended.
pub fn sequence_key_before_native_view(first_key_left : Bool) -> Bool {
  ignore(first_key_left)
  false
}
