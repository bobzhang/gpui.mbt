///|
/// A parsed key stroke: modifiers plus a key name.
#derive(Eq)
pub(all) struct Keystroke {
  modifiers : KeystrokeModifiers
  key : String
  alternate : String?
}

///|
#derive(Eq)
pub(all) struct KeystrokeModifiers {
  mut control : Bool
  mut alt : Bool
  mut shift : Bool
  mut platform : Bool
  mut function : Bool
}

///|
pub fn KeymapContextError::from_keystroke() -> KeymapContextError {
  UnexpectedCharacter
}

///|
fn modifier_default() -> KeystrokeModifiers {
  {
    control: false,
    alt: false,
    shift: false,
    platform: false,
    function: false,
  }
}

///|
fn eq_ignore_ascii_case(left : String, right : String) -> Bool {
  if left.length() != right.length() {
    return false
  }
  for i in 0..<left.length() {
    let a = left.code_unit_at(i).to_int()
    let b = right.code_unit_at(i).to_int()
    let lower_a = if a >= 65 && a <= 90 { a + 32 } else { a }
    let lower_b = if b >= 65 && b <= 90 { b + 32 } else { b }
    if lower_a != lower_b {
      return false
    }
  }
  true
}

///|
/// Parse a space-separated keystroke string such as `ctrl-shift-p` or `space w`.
pub fn Keystroke::parse_sequence(
  source : String,
) -> Result[Array[Keystroke], KeymapContextError] {
  let words = source.split(" ").to_array()
  let result : Array[Keystroke] = []
  for word in words {
    let text = word.to_owned()
    if text == "" {
      continue
    }
    match Keystroke::parse(text) {
      Ok(keystroke) => result.push(keystroke)
      Err(error) => return Err(error)
    }
  }
  if result.length() == 0 {
    Err(UnexpectedCharacter)
  } else {
    Ok(result)
  }
}

///|
/// Parse one keystroke such as `ctrl-a` or `space`.
pub fn Keystroke::parse(
  source : String,
) -> Result[Keystroke, KeymapContextError] {
  let arrow = source.split("->").to_array()
  if arrow.length() == 2 {
    let physical = match Keystroke::parse(arrow[0].to_owned()) {
      Ok(keystroke) => keystroke
      Err(error) => return Err(error)
    }
    return Ok({
      modifiers: physical.modifiers,
      key: physical.key,
      alternate: Some(arrow[1].to_owned()),
    })
  }
  let parts = source.split("-").to_array()
  if parts.length() == 0 {
    return Err(UnexpectedCharacter)
  }
  let modifiers = modifier_default()
  let mut key = ""
  for i in 0..<parts.length() {
    let part = parts[i].to_owned()
    let last = i == parts.length() - 1
    if last {
      key = part
    } else if eq_ignore_ascii_case(part, "ctrl") ||
      eq_ignore_ascii_case(part, "control") {
      modifiers.control = true
    } else if eq_ignore_ascii_case(part, "alt") ||
      eq_ignore_ascii_case(part, "option") {
      modifiers.alt = true
    } else if eq_ignore_ascii_case(part, "shift") {
      modifiers.shift = true
    } else if eq_ignore_ascii_case(part, "cmd") ||
      eq_ignore_ascii_case(part, "super") ||
      eq_ignore_ascii_case(part, "platform") {
      modifiers.platform = true
    } else if eq_ignore_ascii_case(part, "fn") ||
      eq_ignore_ascii_case(part, "function") {
      modifiers.function = true
    } else {
      return Err(UnexpectedCharacter)
    }
  }
  if key == "" {
    Err(UnexpectedCharacter)
  } else {
    Ok({ modifiers, key, alternate: None, })
  }
}

///|
/// Canonical text for one keystroke.
pub fn Keystroke::unparse(self : Keystroke) -> String {
  let mut text = ""
  if self.modifiers.control {
    text = text + "ctrl-"
  }
  if self.modifiers.alt {
    text = text + "alt-"
  }
  if self.modifiers.shift {
    text = text + "shift-"
  }
  if self.modifiers.platform {
    text = text + "cmd-"
  }
  if self.modifiers.function {
    text = text + "fn-"
  }
  text + self.key
}

///|
/// One key binding: a keystroke sequence, an action name, and an optional
/// context predicate. `"NoAction"` represents a disabled binding.
pub(all) struct KeyBinding {
  keystrokes : Array[Keystroke]
  action : String
  predicate : KeyBindingContextPredicate?
  meta : Int32?
}

///|
pub fn KeyBinding::new(
  keystrokes : String,
  action : String,
  context : String?,
) -> Result[KeyBinding, KeymapContextError] {
  let parsed = match Keystroke::parse_sequence(keystrokes) {
    Ok(parsed) => parsed
    Err(error) => return Err(error)
  }
  let predicate = match context {
    Some(text) =>
      match KeyBindingContextPredicate::parse(text) {
        Ok(predicate) => Some(predicate)
        Err(error) => return Err(error)
      }
    None => None
  }
  Ok({ keystrokes: parsed, action, predicate, meta: None, })
}

///|
pub fn KeyBinding::is_no_action(self : KeyBinding) -> Bool {
  self.action == "NoAction"
}

///|
/// An unbind disables one named action in its context.
pub fn KeyBinding::is_unbind(self : KeyBinding) -> Bool {
  self.action.has_prefix("Unbind(") && self.action.has_suffix(")")
}

///|
pub fn KeyBinding::unbind_target(self : KeyBinding) -> String {
  let prefix = 7
  self.action.exact_view(start=prefix, end=self.action.length() - 1).to_owned()
}

///|
/// Text form of the binding's keystrokes, suitable for comparison with upstream.
pub fn KeyBinding::keystrokes_text(self : KeyBinding) -> String {
  let mut text = ""
  for i, keystroke in self.keystrokes {
    if i > 0 {
      text = text + " "
    }
    text = text + keystroke.unparse()
  }
  text
}

///|
pub fn Keymap::bindings_for_action(
  self : Keymap,
  action : String,
) -> Array[KeyBinding] {
  let result : Array[KeyBinding] = []
  for ix in 0..<self.bindings.length() {
    let binding = self.bindings[ix]
    if binding.action != action {
      continue
    }
    let mut disabled = false
    for disabled_ix in 0..<self.bindings.length() {
      if disabled_ix <= ix {
        continue
      }
      let candidate = self.bindings[disabled_ix]
      if !same_keystrokes(candidate.keystrokes, binding.keystrokes) {
        continue
      }
      let context_matches = match candidate.predicate {
        None => true
        Some(disabled_predicate) =>
          match binding.predicate {
            None => false
            Some(predicate) => disabled_predicate.is_superset(predicate)
          }
      }
      if !context_matches {
        continue
      }
      if candidate.is_no_action() ||
        (candidate.is_unbind() && candidate.unbind_target() == binding.action) {
        disabled = true
        break
      }
    }
    if !disabled {
      result.push(binding)
    }
  }
  result
}

///|
/// Mark a binding as coming from a named source. Smaller values are stronger:
/// user bindings are `0`, defaults are larger.
pub fn KeyBinding::with_meta(self : KeyBinding, meta : Int32) -> KeyBinding {
  {
    keystrokes: self.keystrokes,
    action: self.action,
    predicate: self.predicate,
    meta: Some(meta),
  }
}

///|
pub fn KeyBinding::meta_of(self : KeyBinding) -> Int32 {
  match self.meta {
    Some(meta) => meta
    None => 0
  }
}

///|
fn same_keystrokes(left : Array[Keystroke], right : Array[Keystroke]) -> Bool {
  if left.length() != right.length() {
    return false
  }
  for i in 0..<left.length() {
    if left[i] != right[i] {
      return false
    }
  }
  true
}

///|
/// Whether the binding's keystrokes are a prefix of the input. Returns the
/// pending flag when the binding is longer than the typed input.
fn keystroke_matches(binding : Keystroke, typed : Keystroke) -> Bool {
  if binding.modifiers == typed.modifiers && binding.key == typed.key {
    return true
  }
  match typed.alternate {
    Some(alternate) => binding.key == alternate
    None => false
  }
}

///|
fn match_keystrokes(binding : KeyBinding, input : Array[Keystroke]) -> Bool? {
  if input.length() > binding.keystrokes.length() {
    return None
  }
  for i in 0..<input.length() {
    if !keystroke_matches(binding.keystrokes[i], input[i]) {
      return None
    }
  }
  Some(input.length() < binding.keystrokes.length())
}

///|
/// A resolved binding match.
pub(all) struct BindingMatch {
  action : String
  depth : Int32
  index : Int32
}

///|
pub(all) struct Keymap {
  bindings : Array[KeyBinding]
}

///|
pub fn Keymap::new() -> Keymap {
  { bindings: [], }
}

///|
pub fn Keymap::add_bindings(
  self : Keymap,
  bindings : Array[KeyBinding],
) -> Unit {
  for binding in bindings {
    self.bindings.push(binding)
  }
}

///|
pub fn KeyBinding::depth(
  self : KeyBinding,
  contexts : Array[KeyContext],
) -> Int32? {
  match self.predicate {
    Some(predicate) => predicate.depth_of(contexts)
    None => Some(contexts.length())
  }
}

///|
/// Resolve the enabled bindings for typed input. Bindings are ordered by context
/// depth and then by insertion order, later bindings first.
pub fn Keymap::bindings_for_input(
  self : Keymap,
  input : Array[Keystroke],
  contexts : Array[KeyContext],
) -> (Array[BindingMatch], Bool) {
  let matched : Array[(Int32, Int32, KeyBinding)] = []
  let pending : Array[(Int32, KeyBinding)] = []
  for i in 0..<self.bindings.length() {
    let ix = self.bindings.length() - 1 - i
    let binding = self.bindings[ix]
    let pending_match = match match_keystrokes(binding, input) {
      Some(pending) => pending
      None => continue
    }
    let depth = match binding.depth(contexts) {
      Some(depth) => depth
      None => continue
    }
    if pending_match {
      pending.push((ix, binding))
    } else {
      matched.push((depth, ix, binding))
    }
  }
  matched.sort_by(fn(a, b) {
    if a.0 != b.0 {
      b.0.compare(a.0)
    } else {
      b.1.compare(a.1)
    }
  })
  let results : Array[BindingMatch] = []
  let unbound : Array[KeyBinding] = []
  let mut no_action_meta : Int32? = None
  let mut first_binding_index : Int32? = None
  for entry in matched {
    let binding = entry.2
    if binding.is_unbind() {
      unbound.push(binding)
      continue
    }
    let mut blocked = false
    for disabled in unbound {
      if disabled.unbind_target() == binding.action &&
        same_keystrokes(disabled.keystrokes, binding.keystrokes) {
        blocked = true
      }
    }
    if blocked {
      continue
    }
    if binding.is_no_action() {
      let meta = binding.meta_of()
      no_action_meta = Some(
        match no_action_meta {
          Some(existing) => if meta < existing { meta } else { existing }
          None => meta
        },
      )
    } else {
      let suppressed = match no_action_meta {
        Some(meta) => binding.meta_of() >= meta
        None => false
      }
      if !suppressed {
        if first_binding_index == None {
          first_binding_index = Some(entry.1)
        }
        results.push({ action: binding.action, depth: entry.0, index: entry.1, })
      }
    }
  }
  let pending_sequences : Array[Array[Keystroke]] = []
  for i in 0..<pending.length() {
    let (ix, binding) = pending[pending.length() - 1 - i]
    let suppressed = match first_binding_index {
      Some(first) => first > ix
      None => false
    }
    if suppressed {
      continue
    }
    if binding.is_no_action() {
      let kept : Array[Array[Keystroke]] = []
      for sequence in pending_sequences {
        if !same_keystrokes(sequence, binding.keystrokes) {
          kept.push(sequence)
        }
      }
      pending_sequences.clear()
      for sequence in kept {
        pending_sequences.push(sequence)
      }
    } else if !pending_sequences.any(fn(sequence) {
        same_keystrokes(sequence, binding.keystrokes)
      }) {
      pending_sequences.push(binding.keystrokes)
    }
  }
  (results, pending_sequences.length() > 0)
}

///|
/// Bindings that could follow the typed input, in precedence order. Only
/// candidates that would actually dispatch once completed are returned.
pub fn Keymap::possible_next_bindings_for_input(
  self : Keymap,
  input : Array[Keystroke],
  contexts : Array[KeyContext],
) -> Array[KeyBinding] {
  let candidates : Array[(Int32, Int32, KeyBinding)] = []
  for i in 0..<self.bindings.length() {
    let ix = self.bindings.length() - 1 - i
    let binding = self.bindings[ix]
    let pending = match match_keystrokes(binding, input) {
      Some(pending) => pending
      None => continue
    }
    if !pending {
      continue
    }
    if binding.is_no_action() || binding.is_unbind() {
      continue
    }
    let depth = match binding.depth(contexts) {
      Some(depth) => depth
      None => continue
    }
    let full : Array[Keystroke] = []
    for keystroke in input {
      full.push(keystroke)
    }
    for j in input.length()..<binding.keystrokes.length() {
      full.push(binding.keystrokes[j])
    }
    let (matches, _) = self.bindings_for_input(full, contexts)
    if matches.any(fn(m) { m.index == ix }) {
      candidates.push((depth, ix, binding))
    }
  }
  candidates.sort_by(fn(a, b) {
    if a.0 != b.0 {
      b.0.compare(a.0)
    } else {
      b.1.compare(a.1)
    }
  })
  candidates.map(fn(entry) { entry.2 })
}
