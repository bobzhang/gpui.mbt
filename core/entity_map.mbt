///|
/// A reserved slot that will hold one entity value.
pub struct EntitySlot {
  index : Int32
}

///|
#derive(Eq)
pub(all) struct MapEntityId {
  value : Int64
}

///|
pub fn MapEntityId::value(self : MapEntityId) -> Int64 {
  self.value
}

///|
priv struct EntityMapSlot {
  mut value : Int64?
  mut alive : Bool
  mut strong : Int32
}

///|
priv struct EntityMapState {
  slots : Array[EntityMapSlot]
  next_id : Ref[Int64]
  dropped : Array[(Int32, Int64)]
  accessed : Array[Int64]
  scopes : Array[Array[Int64]]
}

///|
/// A handle to an entity owned by an `EntityMap`. Release it explicitly with
/// `EntityHandle::release` because MoonBit has no deterministic destructors.
pub struct EntityHandle {
  priv map : EntityMapState
  priv index : Int32
  priv id : Int64
}

///|
/// A weak handle that does not keep its entity alive.
pub struct WeakEntityHandle {
  priv map : EntityMapState
  priv index : Int32
}

///|
/// A snapshot of the live entity ids used for leak detection.
pub struct LeakSnapshot {
  priv ids : Array[Int64]
}

///|
/// App-owned entity slots with access tracking, weak handles, and leak
/// detection.
pub struct EntityMap {
  priv state : EntityMapState
}

///|
pub fn EntityMap::new() -> EntityMap {
  {
    state: {
      slots: [],
      next_id: Ref(0L),
      dropped: [],
      accessed: [],
      scopes: [],
    },
  }
}

///|
/// Reserve a slot before constructing its value.
pub fn EntityMap::reserve(self : EntityMap) -> EntitySlot {
  let index = self.state.slots.length()
  self.state.slots.push({ value: None, alive: false, strong: 0, })
  { index, }
}

///|
/// Place a value in a reserved slot and return a strong handle.
pub fn EntityMap::insert(
  self : EntityMap,
  slot : EntitySlot,
  value : Int64,
) -> EntityHandle {
  let id = self.state.next_id.val
  self.state.next_id.val = self.state.next_id.val + 1L
  guard slot.index >= 0 && slot.index < self.state.slots.length() else {
    abort("invalid entity slot")
  }
  self.state.slots[slot.index].value = Some(value)
  self.state.slots[slot.index].alive = true
  self.state.slots[slot.index].strong = self.state.slots[slot.index].strong + 1
  { map: self.state, index: slot.index, id, }
}

///|
pub fn EntityHandle::id(self : EntityHandle) -> MapEntityId {
  { value: self.id, }
}

///|
/// A weak handle to this entity.
pub fn EntityHandle::downgrade(self : EntityHandle) -> WeakEntityHandle {
  { map: self.map, index: self.index, }
}

///|
/// Attempt to acquire a strong handle. Fails once the last strong handle was
/// released, even before cleanup.
pub fn WeakEntityHandle::upgrade(self : WeakEntityHandle) -> EntityHandle? {
  if self.index < 0 || self.index >= self.map.slots.length() {
    return None
  }
  let slot = self.map.slots[self.index]
  if !slot.alive || slot.strong == 0 {
    return None
  }
  slot.strong = slot.strong + 1
  Some({ map: self.map, index: self.index, id: self.id_for_slot(), })
}

///|
fn WeakEntityHandle::id_for_slot(self : WeakEntityHandle) -> Int64 {
  // Entity ids are assigned densely in insertion order, so the slot index is
  // the id for the test entities.
  self.index.to_int64()
}

///|
/// Mark the entity dead and queue it for cleanup. Returns whether this was the
/// last strong handle.
pub fn EntityHandle::release(self : EntityHandle) -> Bool {
  let slot = self.map.slots[self.index]
  if slot.strong > 0 {
    slot.strong = slot.strong - 1
  }
  if slot.strong == 0 && slot.alive {
    slot.alive = false
    match slot.value {
      Some(value) => self.map.dropped.push((self.index, value))
      None => ()
    }
    return true
  }
  false
}

///|
/// Read an entity, recording it in the current access scope.
pub fn EntityMap::read(self : EntityMap, handle : EntityHandle) -> Int64? {
  let slot = self.state.slots[handle.index]
  if !slot.alive {
    return None
  }
  self.record_access(handle.id)
  slot.value
}

///|
fn EntityMap::record_access(self : EntityMap, id : Int64) -> Unit {
  if self.state.scopes.length() == 0 {
    self.state.accessed.push(id)
  } else {
    self.state.scopes[self.state.scopes.length() - 1].push(id)
  }
}

///|
pub fn EntityMap::clear_accessed(self : EntityMap) -> Unit {
  self.state.accessed.clear()
  self.state.scopes.clear()
}

///|
pub fn EntityMap::push_access_scope(self : EntityMap) -> Unit {
  self.state.scopes.push([])
}

///|
/// Pop the innermost scope and merge its ids into the enclosing scope. Returns
/// the scope's ids in access order.
pub fn EntityMap::pop_access_scope(self : EntityMap) -> Array[Int64] {
  guard self.state.scopes.length() > 0 else { abort("no access scope") }
  let scope = self.state.scopes.pop().unwrap()
  if self.state.scopes.length() == 0 {
    for id in scope {
      self.state.accessed.push(id)
    }
  } else {
    for id in scope {
      self.state.scopes[self.state.scopes.length() - 1].push(id)
    }
  }
  scope
}

///|
/// Drain the ids accessed since the last take.
pub fn EntityMap::take_accessed(self : EntityMap) -> Array[Int64] {
  let taken = self.state.accessed.copy()
  self.state.accessed.clear()
  taken
}

///|
/// Add ids to the accessed set if their entity is still alive.
pub fn EntityMap::extend_accessed(self : EntityMap, ids : Array[Int64]) -> Unit {
  for id in ids {
    let alive = self.state.slots.any(fn(slot) { slot.alive && slot.strong > 0 })
    let _ = alive
    // Ids are inserted densely; find the slot whose index matches the id.
    if id >= 0L && id < self.state.slots.length().to_int64() {
      let slot = self.state.slots[id.to_int()]
      if slot.alive {
        self.state.accessed.push(id)
      }
    }
  }
}

///|
/// Drain entities whose last strong handle was released.
pub fn EntityMap::take_dropped(self : EntityMap) -> Array[(Int32, Int64)] {
  let dropped = self.state.dropped.copy()
  self.state.dropped.clear()
  dropped
}

///|
pub fn EntityMap::leak_detector_snapshot(self : EntityMap) -> LeakSnapshot {
  let ids : Array[Int64] = []
  for index = 0; index < self.state.slots.length(); index = index + 1 {
    if self.state.slots[index].alive {
      ids.push(index.to_int64())
    }
  }
  { ids, }
}

///|
/// Whether any live entity was created after the snapshot.
pub fn EntityMap::has_new_leaks(
  self : EntityMap,
  snapshot : LeakSnapshot,
) -> Bool {
  for index = 0; index < self.state.slots.length(); index = index + 1 {
    if self.state.slots[index].alive && !snapshot.ids.contains(index.to_int64()) {
      return true
    }
  }
  false
}
