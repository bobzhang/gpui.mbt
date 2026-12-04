///|
/// A key identifying one image or pattern cached in the atlas.
#derive(Eq)
pub(all) enum AtlasKey {
  Image(Int32)
  Pattern(Int32)
}

///|
pub fn AtlasKey::texture_kind(self : AtlasKey) -> Int32 {
  match self {
    Image(_) => 1
    Pattern(_) => 2
  }
}

///|
fn atlas_key_id(key : AtlasKey) -> Int32 {
  match key {
    Image(id) => id
    Pattern(id) => id + 1000000
  }
}

///|
#derive(Eq)
pub struct AtlasTile {
  priv kind : Int32
  priv tile_id : Int32
}

///|
pub fn AtlasTile::kind(self : AtlasTile) -> Int32 {
  self.kind
}

///|
pub fn AtlasTile::tile_id(self : AtlasTile) -> Int32 {
  self.tile_id
}

///|
/// A backend that records insert and remove activity for tests.
pub struct RecordingAtlasBackend {
  insert_calls : Ref[Int32]
  fail_next_insert : Ref[Bool]
  removed_tiles : Ref[Array[AtlasTile]]
  next_tile : Ref[Int32]
}

///|
pub fn RecordingAtlasBackend::new() -> RecordingAtlasBackend {
  {
    insert_calls: Ref(0),
    fail_next_insert: Ref(false),
    removed_tiles: Ref([]),
    next_tile: Ref(0),
  }
}

///|
pub fn RecordingAtlasBackend::insert_calls(
  self : RecordingAtlasBackend,
) -> Int32 {
  self.insert_calls.val
}

///|
pub fn RecordingAtlasBackend::removed_tiles(
  self : RecordingAtlasBackend,
) -> Array[AtlasTile] {
  self.removed_tiles.val
}

///|
pub fn RecordingAtlasBackend::set_fail_next_insert(
  self : RecordingAtlasBackend,
  fail : Bool,
) -> Unit {
  self.fail_next_insert.val = fail
}

///|
/// A keyed tile cache over an atlas backend.
pub struct AtlasState {
  tiles : Map[Int32, AtlasTile]
  backend : RecordingAtlasBackend
}

///|
pub fn AtlasState::new(backend : RecordingAtlasBackend) -> AtlasState {
  { tiles: Map([]), backend, }
}

///|
pub fn AtlasState::backend(self : AtlasState) -> RecordingAtlasBackend {
  self.backend
}

///|
pub fn AtlasState::contains(self : AtlasState, key : AtlasKey) -> Bool {
  self.tiles.contains(atlas_key_id(key))
}

///|
/// Return the cached tile or build and insert a new one. Builder errors and
/// backend errors are both returned without caching.
pub fn AtlasState::get_or_insert_with(
  self : AtlasState,
  key : AtlasKey,
  build : () -> Result[Bool, String],
) -> Result[AtlasTile?, String] {
  let id = atlas_key_id(key)
  match self.tiles.get(id) {
    Some(tile) => Ok(Some(tile))
    None => {
      let built = match build() {
        Ok(built) => built
        Err(error) => return Err(error)
      }
      if !built {
        return Ok(None)
      }
      self.backend.insert_calls.val = self.backend.insert_calls.val + 1
      if self.backend.fail_next_insert.val {
        self.backend.fail_next_insert.val = false
        return Err("backend insert failed")
      }
      let tile = {
        kind: key.texture_kind(),
        tile_id: self.backend.next_tile.val,
      }
      self.backend.next_tile.val = self.backend.next_tile.val + 1
      self.tiles[id] = tile
      Ok(Some(tile))
    }
  }
}

///|
pub fn AtlasState::remove(self : AtlasState, key : AtlasKey) -> Unit {
  let id = atlas_key_id(key)
  match self.tiles.get(id) {
    Some(tile) => {
      self.tiles.remove(id)
      self.backend.removed_tiles.val.push(tile)
    }
    None => ()
  }
}

///|
pub fn AtlasState::remove_where(
  self : AtlasState,
  predicate : (AtlasKey) -> Bool,
) -> Unit {
  let removed : Array[AtlasTile] = []
  for entry in self.tiles.to_array() {
    let (id, tile) = entry
    let key = if id >= 1000000 { Pattern(id - 1000000) } else { Image(id) }
    if predicate(key) {
      removed.push(tile)
    }
  }
  for tile in removed {
    self.backend.removed_tiles.val.push(tile)
  }
  for tile in removed {
    // Find and drop the matching cached tile.
    let keys_to_remove : Array[Int32] = []
    for entry in self.tiles.to_array() {
      if entry.1 == tile {
        keys_to_remove.push(entry.0)
      }
    }
    for id in keys_to_remove {
      self.tiles.remove(id)
    }
  }
}

///|
/// Drop the whole cache and reset the backend through `reset_backend`.
pub fn AtlasState::clear(self : AtlasState, reset_backend : () -> Unit) -> Unit {
  self.tiles.clear()
  reset_backend()
}

///|
/// Frame request sources used to order coalesced frame signals.
#derive(Eq)
pub(all) enum FrameRequestSource {
  NativeCallback
  LocalSchedule
}

///|
/// A coalescing frame-request signal. Only the earliest request is retained.
pub struct PlatformFrameSignal {
  pending : Ref[(Double, FrameRequestSource)?]
  enabled : Bool
}

///|
pub fn PlatformFrameSignal::new(enabled : Bool) -> PlatformFrameSignal {
  { pending: Ref(None), enabled, }
}

///|
/// Capture a frame request timestamp when profiling is enabled. The closure is
/// not evaluated when profiling is disabled.
pub fn PlatformFrameSignal::capture(
  self : PlatformFrameSignal,
  now : () -> Double,
) -> Double? {
  if self.enabled {
    Some(now())
  } else {
    None
  }
}

///|
pub fn PlatformFrameSignal::record(
  self : PlatformFrameSignal,
  at : Double,
  source : FrameRequestSource,
) -> Unit {
  if !self.enabled {
    return
  }
  match self.pending.val {
    Some((existing, _)) =>
      if at < existing {
        self.pending.val = Some((at, source))
      }
    None => self.pending.val = Some((at, source))
  }
}

///|
/// Take the earliest recorded request, if any.
pub fn PlatformFrameSignal::take(
  self : PlatformFrameSignal,
) -> (Double, FrameRequestSource)? {
  let value = self.pending.val
  self.pending.val = None
  value
}
