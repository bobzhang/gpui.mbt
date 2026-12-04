///|
/// A node in the dispatch tree. Each node may attach a key context, and
/// contexts along the dispatch path participate in binding resolution.
pub struct DispatchNode {
  mut context : KeyContext?
  parent : Int32?
}

///|
#derive(Eq)
pub(all) struct DispatchNodeId {
  value : Int32
}

///|
pub struct DispatchResult {
  pending : Array[Keystroke]
  pending_has_binding : Bool
  bindings : Array[BindingMatch]
}

///|
pub fn DispatchResult::pending(self : DispatchResult) -> Array[Keystroke] {
  self.pending
}

///|
pub fn DispatchResult::pending_has_binding(self : DispatchResult) -> Bool {
  self.pending_has_binding
}

///|
pub fn DispatchResult::bindings(self : DispatchResult) -> Array[BindingMatch] {
  self.bindings
}

///|
/// Resolves key bindings against a stack of key contexts.
pub struct DispatchTree {
  nodes : Array[DispatchNode]
  node_stack : Array[Int32]
  keymap : Keymap
}

///|
pub fn DispatchTree::new(keymap : Keymap) -> DispatchTree {
  { nodes: [], node_stack: [], keymap, }
}

///|
pub fn DispatchTree::push_node(self : DispatchTree) -> DispatchNodeId {
  let parent = if self.node_stack.length() == 0 {
    None
  } else {
    Some(self.node_stack[self.node_stack.length() - 1])
  }
  let id = self.nodes.length()
  self.nodes.push({ context: None, parent, })
  self.node_stack.push(id)
  { value: id, }
}

///|
pub fn DispatchTree::pop_node(self : DispatchTree) -> Unit {
  ignore(self.node_stack.pop())
}

///|
pub fn DispatchTree::set_key_context(
  self : DispatchTree,
  context : KeyContext,
) -> Unit {
  guard self.node_stack.length() > 0 else { abort("no dispatch node") }
  let id = self.node_stack[self.node_stack.length() - 1]
  self.nodes[id].context = Some(context)
}

///|
/// The node ids from the root to `node_id`.
pub fn DispatchTree::dispatch_path(
  self : DispatchTree,
  node_id : DispatchNodeId,
) -> Array[Int32] {
  let path : Array[Int32] = []
  let mut current : Int32? = Some(node_id.value)
  while current is Some(id) {
    path.push(id)
    current = self.nodes[id].parent
  }
  let reversed : Array[Int32] = []
  let mut index = path.length() - 1
  while index >= 0 {
    reversed.push(path[index])
    index = index - 1
  }
  reversed
}

///|
fn DispatchTree::contexts_for_path(
  self : DispatchTree,
  path : Array[Int32],
) -> Array[KeyContext] {
  let contexts : Array[KeyContext] = []
  for id in path {
    match self.nodes[id].context {
      Some(context) => contexts.push(context)
      None => ()
    }
  }
  contexts
}

///|
fn DispatchTree::resolved_action(
  self : DispatchTree,
  keystrokes : Array[Keystroke],
  contexts : Array[KeyContext],
) -> String? {
  let (matches, _) = self.keymap.bindings_for_input(keystrokes, contexts)
  if matches.length() == 0 {
    None
  } else {
    Some(matches[0].action)
  }
}

///|
fn DispatchTree::matches_predicate_and_not_shadowed(
  self : DispatchTree,
  binding : KeyBinding,
  contexts : Array[KeyContext],
) -> Bool {
  match self.resolved_action(binding.keystrokes, contexts) {
    Some(action) => action == binding.action
    None => false
  }
}

///|
/// All bindings for `action` that match `contexts` and are not shadowed by a
/// higher-precedence binding for the same keystrokes, in increasing precedence.
pub fn DispatchTree::bindings_for_action(
  self : DispatchTree,
  action : String,
  contexts : Array[KeyContext],
) -> Array[KeyBinding] {
  let result : Array[KeyBinding] = []
  for binding in self.keymap.bindings_for_action(action) {
    if self.matches_predicate_and_not_shadowed(binding, contexts) {
      result.push(binding)
    }
  }
  result
}

///|
pub fn DispatchTree::highest_precedence_binding_for_action(
  self : DispatchTree,
  action : String,
  contexts : Array[KeyContext],
) -> KeyBinding? {
  let bindings = self.bindings_for_action(action, contexts)
  if bindings.length() == 0 {
    None
  } else {
    Some(bindings[bindings.length() - 1])
  }
}

///|
/// Process one keystroke, returning any completed bindings and the new pending
/// input sequence.
pub fn DispatchTree::dispatch_key(
  self : DispatchTree,
  input : Array[Keystroke],
  keystroke : Keystroke,
  dispatch_path : Array[Int32],
) -> DispatchResult {
  let contexts = self.contexts_for_path(dispatch_path)
  let combined : Array[Keystroke] = []
  for typed in input {
    combined.push(typed)
  }
  combined.push(keystroke)
  let (bindings, pending) = self.keymap.bindings_for_input(combined, contexts)
  if pending {
    {
      pending: combined,
      pending_has_binding: bindings.length() > 0,
      bindings: [],
    }
  } else {
    { pending: [], pending_has_binding: false, bindings, }
  }
}
