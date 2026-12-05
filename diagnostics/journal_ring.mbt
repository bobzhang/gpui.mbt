///|
/// The outcome of one ring drain.
pub struct JournalRingDrain {
  entries : Array[UInt64]
  lost : UInt64
}

///|
pub fn JournalRingDrain::entries(self : JournalRingDrain) -> Array[UInt64] {
  self.entries.copy()
}

///|
pub fn JournalRingDrain::lost(self : JournalRingDrain) -> UInt64 {
  self.lost
}

///|
/// A bounded foreground journal ring with independent collector cursors.
pub struct JournalRing {
  priv capacity : Int32
  priv pending_capacity : Int32
  priv pending : Array[UInt64]
  priv slots : Array[UInt64]
  priv next_sequence : Ref[UInt64]
  priv lost_total : Ref[UInt64]
}

///|
pub fn JournalRing::new(
  capacity : Int32,
  pending_capacity : Int32,
) -> JournalRing {
  {
    capacity,
    pending_capacity,
    pending: [],
    slots: [],
    next_sequence: Ref(0),
    lost_total: Ref(0),
  }
}

///|
pub fn JournalRing::pending_capacity(self : JournalRing) -> Int32 {
  self.pending_capacity
}

///|
/// Publish one entry into the pending buffer, flushing when full.
pub fn JournalRing::publish_one(self : JournalRing) -> UInt64 {
  let sequence = self.next_sequence.val
  self.pending.push(sequence)
  self.next_sequence.val = sequence + 1UL
  self.flush_pending()
  sequence
}

///|
pub fn JournalRing::flush_pending(self : JournalRing) -> Unit {
  for sequence in self.pending {
    if self.slots.length() >= self.capacity.to_int() {
      ignore(self.slots.remove(0))
    }
    self.slots.push(sequence)
  }
  self.pending.clear()
}

///|
fn JournalRing::oldest(self : JournalRing) -> UInt64? {
  if self.slots.length() == 0 {
    None
  } else {
    Some(self.slots[0])
  }
}

///|
/// Drain entries newer than the collector's cursor.
pub fn JournalRing::collect(
  self : JournalRing,
  cursor : Ref[UInt64],
) -> JournalRingDrain {
  let oldest = self.oldest()
  let mut lost = 0UL
  match oldest {
    Some(oldest) =>
      if cursor.val < oldest {
        lost = oldest - cursor.val
        cursor.val = oldest
      }
    None => ()
  }
  let entries : Array[UInt64] = []
  for sequence in self.slots {
    if sequence >= cursor.val {
      entries.push(sequence)
      cursor.val = sequence + 1UL
    }
  }
  self.lost_total.val = self.lost_total.val + lost
  { entries, lost, }
}

///|
pub fn JournalRing::lost_total(self : JournalRing) -> UInt64 {
  self.lost_total.val
}

///|
/// A reference model of the ring used to cross-check the candidate.
pub struct JournalRingReference {
  priv capacity : Int32
  priv slots : Array[UInt64]
  priv next_sequence : Ref[UInt64]
}

///|
pub fn JournalRingReference::new(capacity : Int32) -> JournalRingReference {
  { capacity, slots: [], next_sequence: Ref(0UL), }
}

///|
pub fn JournalRingReference::publish_one(self : JournalRingReference) -> Unit {
  if self.slots.length() >= self.capacity.to_int() {
    ignore(self.slots.remove(0))
  }
  self.slots.push(self.next_sequence.val)
  self.next_sequence.val = self.next_sequence.val + 1UL
}

///|
pub fn JournalRingReference::collect(
  self : JournalRingReference,
  cursor : Ref[UInt64],
) -> JournalRingDrain {
  let entries : Array[UInt64] = []
  let mut lost = 0UL
  if self.slots.length() > 0 {
    let oldest = self.slots[0]
    if cursor.val < oldest {
      lost = oldest - cursor.val
      cursor.val = oldest
    }
  }
  for sequence in self.slots {
    if sequence >= cursor.val {
      entries.push(sequence)
      cursor.val = sequence + 1UL
    }
  }
  { entries, lost, }
}
