///|
/// Primitive kinds ordered as in the upstream scene, used to break ties between
/// bounds sharing one ordering.
pub(all) enum BoundsTreeKind {
  Shadow
  Quad
  Path
  Underline
  MonochromeSprite
  SubpixelSprite
  PolychromeSprite
  Surface
  NativeView
}

///|
fn bounds_tree_kind_rank(kind : BoundsTreeKind) -> Int32 {
  match kind {
    Shadow => 0
    Quad => 1
    Path => 2
    Underline => 3
    MonochromeSprite => 4
    SubpixelSprite => 5
    PolychromeSprite => 6
    Surface => 7
    NativeView => 8
  }
}

///|
/// An axis-aligned box stored as corners.
#derive(Eq)
pub(all) struct TreeBounds {
  min_x : Double
  min_y : Double
  max_x : Double
  max_y : Double
}

///|
pub fn TreeBounds::new(
  x : Double,
  y : Double,
  width : Double,
  height : Double,
) -> TreeBounds {
  { min_x: x, min_y: y, max_x: x + width, max_y: y + height, }
}

///|
pub fn TreeBounds::intersects(self : TreeBounds, other : TreeBounds) -> Bool {
  self.min_x < other.max_x &&
  self.max_x > other.min_x &&
  self.min_y < other.max_y &&
  self.max_y > other.min_y
}

///|
pub fn TreeBounds::contains(self : TreeBounds, inner : TreeBounds) -> Bool {
  self.min_x <= inner.min_x &&
  inner.max_x <= self.max_x &&
  self.min_y <= inner.min_y &&
  inner.max_y <= self.max_y
}

///|
pub fn TreeBounds::union(self : TreeBounds, other : TreeBounds) -> TreeBounds {
  {
    min_x: if self.min_x < other.min_x {
      self.min_x
    } else {
      other.min_x
    },
    min_y: if self.min_y < other.min_y {
      self.min_y
    } else {
      other.min_y
    },
    max_x: if self.max_x > other.max_x {
      self.max_x
    } else {
      other.max_x
    },
    max_y: if self.max_y > other.max_y {
      self.max_y
    } else {
      other.max_y
    },
  }
}

///|
priv struct TreeHistoryEntry {
  bounds : TreeBounds
  ordering : Int32
  kind_rank : Int32
}

///|
priv struct TreeStoredEntry {
  bounds : TreeBounds
  ordering : Int32
}

///|
/// Assigns paint orderings to overlapping bounds and keeps only bounds that can
/// still affect a future query.
pub struct TreeBoundsStore {
  priv history : Array[TreeHistoryEntry]
  priv stored : Ref[Array[TreeStoredEntry]]
  priv scene_bounds : Ref[TreeBounds?]
}

///|
pub fn TreeBoundsStore::new() -> TreeBoundsStore {
  { history: [], stored: Ref([]), scene_bounds: Ref(None), }
}

///|
pub fn TreeBoundsStore::clear(self : TreeBoundsStore) -> Unit {
  self.history.clear()
  self.stored.val.clear()
  self.scene_bounds.val = None
}

///|
pub fn TreeBoundsStore::stored_count(self : TreeBoundsStore) -> Int32 {
  self.stored.val.length()
}

///|
pub fn TreeBoundsStore::scene_bounds(self : TreeBoundsStore) -> TreeBounds? {
  self.scene_bounds.val
}

///|
/// The ordering a new bounds receives: one above the greatest ordering among
/// intersecting bounds unless that bound's kind may share the new ordering.
pub fn TreeBoundsStore::next_ordering(
  self : TreeBoundsStore,
  bounds : TreeBounds,
  max_shared_rank : Int32,
) -> Int32 {
  let mut best : (Int32, Int32)? = None
  for entry in self.history {
    if entry.bounds.intersects(bounds) {
      let candidate = (entry.ordering, entry.kind_rank)
      best = Some(
        match best {
          Some(current) =>
            if candidate.0 > current.0 ||
              (candidate.0 == current.0 && candidate.1 > current.1) {
              candidate
            } else {
              current
            }
          None => candidate
        },
      )
    }
  }
  match best {
    None => 1
    Some((ordering, kind_rank)) =>
      if kind_rank <= max_shared_rank {
        ordering
      } else {
        ordering + 1
      }
  }
}

///|
/// Insert a bounds and return its ordering.
pub fn TreeBoundsStore::insert(
  self : TreeBoundsStore,
  bounds : TreeBounds,
  kind : BoundsTreeKind,
  max_shared_kind : BoundsTreeKind,
) -> Int32 {
  let ordering = self.next_ordering(
    bounds,
    bounds_tree_kind_rank(max_shared_kind),
  )
  let kind_rank = bounds_tree_kind_rank(kind)
  self.history.push({ bounds, ordering, kind_rank, })
  let mut dropped = false
  for entry in self.stored.val {
    if entry.bounds.intersects(bounds) &&
      entry.ordering >= ordering &&
      entry.bounds.contains(bounds) {
      dropped = true
    }
  }
  if !dropped {
    let kept : Array[TreeStoredEntry] = []
    for entry in self.stored.val {
      if !(bounds.contains(entry.bounds) && ordering >= entry.ordering) {
        kept.push(entry)
      }
    }
    kept.push({ bounds, ordering, })
    self.stored.val = kept
    self.scene_bounds.val = match self.scene_bounds.val {
      Some(existing) => Some(existing.union(bounds))
      None => Some(bounds)
    }
  }
  ordering
}
