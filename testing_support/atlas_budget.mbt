///|
/// A retained image atlas tile.
pub struct AtlasTile {
  texture : Int32
  bytes : Int32
  last_used : Int32
  evict_when_inactive : Bool
}

///|
/// Inactive-tile budget accounting for a window's image atlas cache.
pub struct AtlasBudgetModel {
  priv max_inactive_bytes : Int32
  priv counter : Ref[Int32]
  priv tiles : Map[Int32, AtlasTile]
  priv live : Map[Int32, Bool]
  priv fixed_texture_bytes : Int32?
}

///|
pub fn AtlasBudgetModel::new(max_inactive_bytes : Int32) -> AtlasBudgetModel {
  {
    max_inactive_bytes,
    counter: Ref(0),
    tiles: Map([]),
    live: Map([]),
    fixed_texture_bytes: None,
  }
}

///|
pub fn AtlasBudgetModel::new_with_fixed_texture_bytes(
  max_inactive_bytes : Int32,
  texture_bytes : Int32,
) -> AtlasBudgetModel {
  {
    max_inactive_bytes,
    counter: Ref(0),
    tiles: Map([]),
    live: Map([]),
    fixed_texture_bytes: Some(texture_bytes),
  }
}

///|
fn atlas_key(image : Int32, frame : Int32) -> Int32 {
  image * 1000 + frame
}

///|
pub fn AtlasBudgetModel::record_painted(
  self : AtlasBudgetModel,
  image : Int32,
  frame : Int32,
  frame_count : Int32,
  bytes : Int32,
  texture : Int32,
) -> Unit {
  self.live[image] = true
  let evict = frame_count > 1 && bytes * frame_count > self.max_inactive_bytes
  self.tiles[atlas_key(image, frame)] = {
    texture,
    bytes,
    last_used: self.counter.val,
    evict_when_inactive: evict,
  }
}

///|
/// How texture bytes are attributed for a texture with the given tiles.
pub fn AtlasBudgetModel::texture_bytes(
  self : AtlasBudgetModel,
  texture : Int32,
  tile_bytes_sum : Int32,
) -> Int32 {
  ignore(texture)
  match self.fixed_texture_bytes {
    Some(bytes) => bytes
    None => tile_bytes_sum
  }
}

///|
/// Complete a frame, marking `painted` as used and evicting inactive tiles over budget.
pub fn AtlasBudgetModel::finish_frame(
  self : AtlasBudgetModel,
  painted : Array[(Int32, Int32)],
) -> Unit {
  self.counter.val = self.counter.val + 1
  let current = self.counter.val
  for params in painted {
    let key = atlas_key(params.0, params.1)
    if self.tiles.contains(key) {
      let tile = self.tiles[key]
      self.tiles[key] = {
        texture: tile.texture,
        bytes: tile.bytes,
        last_used: current,
        evict_when_inactive: tile.evict_when_inactive,
      }
    }
  }
  let inactive : Array[Int32] = []
  let keys = self.tiles.keys().collect()
  for key in keys {
    let tile = self.tiles[key]
    if tile.last_used == current {
      continue
    }
    let image = key / 1000
    let dropped = match self.live.get(image) {
      Some(alive) => !alive
      None => true
    }
    if tile.evict_when_inactive || dropped {
      self.tiles.remove(key)
    } else {
      inactive.push(key)
    }
  }
  if inactive.length() == 0 {
    return
  }
  // Group inactive tiles by texture and attribute retained texture bytes.
  let textures : Map[Int32, (Bool, Int32, Int32, Array[Int32])] = Map([])
  let active_textures : Map[Int32, Bool] = Map([])
  for key in self.tiles.keys().collect() {
    let tile = self.tiles[key]
    let tex = tile.texture
    if tile.last_used == current {
      active_textures[tex] = true
    } else {
      let group = match textures.get(tex) {
        Some(existing) => existing
        None => (false, 0, 0, [])
      }
      if !group.3.contains(key) {
        let keys = group.3.copy()
        keys.push(key)
        textures[tex] = (
          false,
          group.1.max(tile.last_used),
          group.2 + tile.bytes,
          keys,
        )
      }
    }
  }
  let total = Ref(0)
  let groups : Array[(Int32, Int32, Array[Int32])] = []
  for tex in textures.keys().collect() {
    let (_, max_last, sum, keys) = textures[tex]
    if keys.length() == 0 {
      continue
    }
    let retained = match active_textures.get(tex) {
      Some(true) => sum
      _ => {
        let bytes = self.texture_bytes(tex, sum)
        if bytes == 0 {
          sum
        } else {
          bytes
        }
      }
    }
    total.val = total.val + retained
    groups.push((max_last, retained, keys))
  }
  if total.val > self.max_inactive_bytes {
    let sorted = groups.copy()
    sorted.sort_by(fn(a, b) {
      if a.0 < b.0 {
        -1
      } else if a.0 > b.0 {
        1
      } else {
        0
      }
    })
    for group in sorted {
      if total.val <= self.max_inactive_bytes {
        break
      }
      for key in group.2 {
        self.tiles.remove(key)
      }
      total.val = total.val - group.1
    }
  }
}

///|
/// Mark frames due to eviction when their image asks to be dropped.
pub fn AtlasBudgetModel::request_drop(
  self : AtlasBudgetModel,
  image : Int32,
  frame_count : Int32,
  rendered_painted : Array[Int32],
  next_painted : Array[Int32],
) -> Unit {
  for frame in 0..<frame_count {
    let key = atlas_key(image, frame)
    if rendered_painted.contains(frame) || next_painted.contains(frame) {
      if self.tiles.contains(key) {
        let tile = self.tiles[key]
        self.tiles[key] = {
          texture: tile.texture,
          bytes: tile.bytes,
          last_used: tile.last_used,
          evict_when_inactive: true,
        }
      }
    } else {
      self.tiles.remove(key)
    }
  }
}

///|
pub fn AtlasBudgetModel::drop_arc(
  self : AtlasBudgetModel,
  image : Int32,
) -> Unit {
  self.live[image] = false
}

///|
/// Reap tiles whose image Arc has been dropped and which were not painted.
pub fn AtlasBudgetModel::reap(
  self : AtlasBudgetModel,
  painted : Array[(Int32, Int32)],
) -> Unit {
  let keys = self.tiles.keys().collect()
  for key in keys {
    let image = key / 1000
    let dropped = match self.live.get(image) {
      Some(alive) => !alive
      None => true
    }
    if dropped {
      let frame = key % 1000
      if !painted.contains((image, frame)) {
        self.tiles.remove(key)
      }
    }
  }
}

///|
pub fn AtlasBudgetModel::has(
  self : AtlasBudgetModel,
  image : Int32,
  frame : Int32,
) -> Bool {
  self.tiles.contains(atlas_key(image, frame))
}

///|
pub fn AtlasBudgetModel::tile_count(self : AtlasBudgetModel) -> Int32 {
  self.tiles.length()
}

///|
/// Keys in a sprite atlas that a scale-factor change invalidates.
pub struct AtlasKeySet {
  priv keys : Ref[Array[String]]
}

///|
pub fn AtlasKeySet::new() -> AtlasKeySet {
  { keys: Ref([]), }
}

///|
pub fn AtlasKeySet::insert(self : AtlasKeySet, key : String) -> Unit {
  self.keys.val.push(key)
}

///|
/// Scale changes evict glyph and SVG keys but keep image tiles.
pub fn AtlasKeySet::on_scale_change(self : AtlasKeySet) -> Array[String] {
  let kept : Array[String] = []
  for key in self.keys.val {
    let parts = key.split(":").collect()
    if parts[0].to_owned() == "image" {
      kept.push(key)
    }
  }
  self.keys.val = kept.copy()
  kept
}

///|
pub fn AtlasKeySet::has(self : AtlasKeySet, key : String) -> Bool {
  self.keys.val.contains(key)
}
