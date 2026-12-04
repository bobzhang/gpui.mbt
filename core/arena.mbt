///|
/// A frame-scoped bump allocator. Allocations stay valid until `clear`, which
/// is deferred while an enclosing scope is active (for example a nested draw).
pub struct Arena {
  chunk_size : Int32
  chunk_count : Ref[Int32]
  offset : Ref[Int32]
  scope_depth : Ref[Int32]
  generation : Ref[Int64]
  elements : Array[(() -> Unit)?]
}

///|
pub fn Arena::new(chunk_size : Int32) -> Arena {
  {
    chunk_size,
    chunk_count: Ref(1),
    offset: Ref(0),
    scope_depth: Ref(0),
    generation: Ref(0L),
    elements: [],
  }
}

///|
pub fn Arena::capacity(self : Arena) -> Int32 {
  self.chunk_count.val * self.chunk_size
}

///|
pub fn Arena::begin_scope(self : Arena) -> Unit {
  self.scope_depth.val = self.scope_depth.val + 1
}

///|
/// Ends the innermost scope. Returns an error when no scope is active, which is
/// a panic upstream because it could allow a premature clear.
pub fn Arena::end_scope(self : Arena) -> Result[Unit, String] {
  if self.scope_depth.val == 0 {
    return Err("Arena::end_scope called without a matching begin_scope")
  }
  self.scope_depth.val = self.scope_depth.val - 1
  Ok(())
}

///|
/// Drops all allocations and resets the arena unless a scope is still active.
pub fn Arena::clear(self : Arena) -> Unit {
  if self.scope_depth.val > 0 {
    return
  }
  self.generation.val = self.generation.val + 1L
  for element in self.elements {
    match element {
      Some(on_drop) => on_drop()
      None => ()
    }
  }
  self.elements.clear()
  self.chunk_count.val = 1
  self.offset.val = 0
}

///|
fn align_up(value : Int32, alignment : Int32) -> Int32 {
  let remainder = value % alignment
  if remainder == 0 {
    value
  } else {
    value + alignment - remainder
  }
}

///|
/// Allocate `size` bytes with `alignment`, storing an integer value and an
/// optional drop hook invoked when the arena is actually cleared.
pub fn Arena::alloc(
  self : Arena,
  size : Int32,
  alignment : Int32,
  value : Int64,
  on_drop : (() -> Unit)?,
) -> ArenaRef {
  let aligned = align_up(self.offset.val, alignment)
  if aligned + size > self.chunk_size {
    self.chunk_count.val = self.chunk_count.val + 1
    self.offset.val = 0
  }
  let offset = align_up(self.offset.val, alignment)
  self.offset.val = offset + size
  let address = (self.chunk_count.val - 1) * 65536 + offset
  self.elements.push(on_drop)
  { token: self.generation, creation: self.generation.val, value, address, }
}

///|
/// A reference into an arena. Reads are checked against the arena generation.
pub struct ArenaRef {
  token : Ref[Int64]
  creation : Int64
  value : Int64
  address : Int32
}

///|
pub fn ArenaRef::valid(self : ArenaRef) -> Bool {
  self.token.val == self.creation
}

///|
pub fn ArenaRef::read(self : ArenaRef) -> Result[Int64, String] {
  if !self.valid() {
    return Err(
      "attempted to dereference an ArenaRef after its Arena was cleared",
    )
  }
  Ok(self.value)
}

///|
pub fn ArenaRef::alignment_offset(self : ArenaRef, alignment : Int32) -> Int32 {
  self.address % alignment
}

///|
pub fn ArenaRef::address(self : ArenaRef) -> Int32 {
  self.address
}
