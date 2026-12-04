///|
/// A handle to a subscriber registration. MoonBit has no deterministic
/// destructors, so call `SubscriberSet::unsubscribe` when it should stop.
pub struct SubscriberHandle {
  priv state : Ref[SubscriberHandleState]
}

///|
priv struct SubscriberHandleState {
  id : Int32
  emitter : Int32
  mut active : Bool
}

///|
/// Return whether this registration can still receive callbacks.
pub fn SubscriberHandle::is_active(self : SubscriberHandle) -> Bool {
  self.state.val.active
}

///|
priv struct SubscriberEntry[T] {
  value : T
  mut active : Bool
  mut dropped : Bool
}

///|
priv struct SubscriberSetState[T] {
  mut next_id : Int32
  entries : Map[Int32, Map[Int32, SubscriberEntry[T]]]
  order : Map[Int32, Array[Int32]]
}

///|
/// A set of subscribers grouped by emitter key with deferred activation.
/// Pending subscriptions are skipped by `retain` and excluded from `remove`
/// until their activation function runs.
pub struct SubscriberSet[T] {
  priv state : Ref[SubscriberSetState[T]]
}

///|
pub fn[T] SubscriberSet::new() -> SubscriberSet[T] {
  { state: Ref({ next_id: 0, entries: Map([]), order: Map([]), }), }
}

///|
pub fn[T] SubscriberSet::insert(
  self : SubscriberSet[T],
  emitter : Int32,
  value : T,
) -> SubscriberHandle {
  let (handle, activate) = self.insert_pending(emitter, value)
  activate()
  handle
}

///|
pub fn[T] SubscriberSet::insert_pending(
  self : SubscriberSet[T],
  emitter : Int32,
  value : T,
) -> (SubscriberHandle, () -> Unit) {
  let state = self.state
  let id = state.val.next_id
  state.val.next_id = id + 1
  match state.val.entries.get(emitter) {
    Some(entries) => entries[id] = { value, active: false, dropped: false, }
    None =>
      state.val.entries[emitter] = Map([
        (id, { value, active: false, dropped: false, }),
      ])
  }
  match state.val.order.get(emitter) {
    Some(order) => order.push(id)
    None => state.val.order[emitter] = [id]
  }
  let handle_state = Ref({ id, emitter, active: false, })
  let handle : SubscriberHandle = { state: handle_state, }
  let activate = fn() {
    guard !handle_state.val.active else { return }
    match state.val.entries.get(emitter) {
      Some(entries) =>
        match entries.get(id) {
          Some(entry) if !entry.dropped => {
            entry.active = true
            handle_state.val.active = true
          }
          _ => ()
        }
      None => ()
    }
  }
  (handle, activate)
}

///|
pub fn[T] SubscriberSet::retain(
  self : SubscriberSet[T],
  emitter : Int32,
  callback : (T) -> Bool,
) -> Unit {
  let state = self.state
  let taken : Map[Int32, SubscriberEntry[T]] = Map([])
  match state.val.entries.get(emitter) {
    Some(entries) => {
      for pair in entries {
        taken[pair.0] = pair.1
      }
      state.val.entries[emitter] = Map([])
    }
    None => return
  }
  let ids = match state.val.order.get(emitter) {
    Some(order) => order.copy()
    None => []
  }
  for id in ids {
    match taken.get(id) {
      Some(entry) => {
        if entry.dropped {
          continue
        }
        if entry.active {
          if callback(entry.value) && !entry.dropped {
            match state.val.entries.get(emitter) {
              Some(entries) => entries[id] = entry
              None => state.val.entries[emitter] = Map([(id, entry)])
            }
          }
        } else {
          match state.val.entries.get(emitter) {
            Some(entries) => entries[id] = entry
            None => state.val.entries[emitter] = Map([(id, entry)])
          }
        }
      }
      None => ()
    }
  }
}

///|
pub fn[T] SubscriberSet::remove(
  self : SubscriberSet[T],
  emitter : Int32,
) -> Array[T] {
  let state = self.state
  let values : Array[T] = []
  let remaining : Map[Int32, SubscriberEntry[T]] = Map([])
  match state.val.entries.get(emitter) {
    Some(entries) =>
      match state.val.order.get(emitter) {
        Some(order) =>
          for id in order {
            match entries.get(id) {
              Some(entry) =>
                if entry.active && !entry.dropped {
                  values.push(entry.value)
                } else if !entry.dropped {
                  remaining[id] = entry
                }
              None => ()
            }
          }
        None => ()
      }
    None => ()
  }
  state.val.entries[emitter] = remaining
  let kept : Array[Int32] = []
  match state.val.order.get(emitter) {
    Some(order) =>
      for id in order {
        if remaining.contains(id) {
          kept.push(id)
        }
      }
    None => ()
  }
  state.val.order[emitter] = kept
  values
}

///|
/// Deactivate one registration. Repeated calls are harmless.
pub fn[T] SubscriberSet::unsubscribe(
  self : SubscriberSet[T],
  emitter : Int32,
  handle : SubscriberHandle,
) -> Unit {
  let state = self.state
  handle.state.val.active = false
  guard handle.state.val.emitter == emitter else { return }
  let id = handle.state.val.id
  match state.val.entries.get(emitter) {
    Some(entries) =>
      match entries.get(id) {
        Some(entry) => {
          entry.dropped = true
          if !entry.active {
            entries.remove(id)
            match state.val.order.get(emitter) {
              Some(order) => {
                let kept : Array[Int32] = []
                for existing in order {
                  if existing != id {
                    kept.push(existing)
                  }
                }
                state.val.order[emitter] = kept
              }
              None => ()
            }
          }
        }
        None => ()
      }
    None => ()
  }
}

///|
pub fn[T] SubscriberSet::subscribe_all(
  self : SubscriberSet[T],
  emitter : Int32,
  values : Array[T],
) -> Array[SubscriberHandle] {
  values.map(fn(value) { self.insert(emitter, value) })
}

///|
/// A subscriber set with a single implicit emitter.
pub struct SingleSubscriberSet[T] {
  priv set : SubscriberSet[T]
}

///|
pub fn[T] SingleSubscriberSet::new() -> SingleSubscriberSet[T] {
  { set: SubscriberSet::new(), }
}

///|
pub fn[T] SingleSubscriberSet::insert(
  self : SingleSubscriberSet[T],
  value : T,
) -> SubscriberHandle {
  self.set.insert(0, value)
}

///|
pub fn[T] SingleSubscriberSet::insert_pending(
  self : SingleSubscriberSet[T],
  value : T,
) -> (SubscriberHandle, () -> Unit) {
  self.set.insert_pending(0, value)
}

///|
pub fn[T] SingleSubscriberSet::retain(
  self : SingleSubscriberSet[T],
  callback : (T) -> Bool,
) -> Unit {
  self.set.retain(0, callback)
}

///|
pub fn[T] SingleSubscriberSet::remove(
  self : SingleSubscriberSet[T],
) -> Array[T] {
  self.set.remove(0)
}

///|
pub fn[T] SingleSubscriberSet::unsubscribe(
  self : SingleSubscriberSet[T],
  handle : SubscriberHandle,
) -> Unit {
  self.set.unsubscribe(0, handle)
}
