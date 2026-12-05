///|
/// A load result observable by the probe.
#derive(Eq)
pub(all) enum AssetResult {
  AssetOk(Int32)
  AssetErr(String)
}

///|
/// State of an entry in the asset cache.
#derive(Eq)
pub(all) enum AssetEntryState {
  AssetLoading(Int32)
  AssetLoaded(AssetResult)
}

///|
/// The asset cache keyed by a source id, modeling workers, cancellation,
/// replacement, and publish ordering.
pub struct AssetCacheModel {
  priv entries : Map[Int32, AssetEntryState]
  priv pending : Map[Int32, AssetResult]
  priv load_count : Ref[Int32]
  priv completion_count : Ref[Int32]
  priv next_worker : Ref[Int32]
}

///|
pub fn AssetCacheModel::new() -> AssetCacheModel {
  {
    entries: Map([]),
    pending: Map([]),
    load_count: Ref(0),
    completion_count: Ref(0),
    next_worker: Ref(1),
  }
}

///|
pub fn AssetCacheModel::fetch(
  self : AssetCacheModel,
  source : Int32,
) -> AssetResult? {
  match self.entries.get(source) {
    Some(AssetLoaded(value)) => Some(value)
    Some(AssetLoading(_)) => None
    None => {
      self.load_count.val = self.load_count.val + 1
      self.entries[source] = AssetLoading(self.next_worker.val)
      self.next_worker.val = self.next_worker.val + 1
      None
    }
  }
}

///|
pub fn AssetCacheModel::load_count(self : AssetCacheModel) -> Int32 {
  self.load_count.val
}

///|
/// Deliver a worker completion; it becomes visible only after publish.
pub fn AssetCacheModel::worker_send(
  self : AssetCacheModel,
  source : Int32,
  worker : Int32,
  result : AssetResult,
) -> Bool {
  self.completion_count.val = self.completion_count.val + 1
  match self.entries.get(source) {
    Some(AssetLoading(current)) =>
      if current == worker {
        self.pending[source] = result
        true
      } else {
        false
      }
    _ => false
  }
}

///|
pub fn AssetCacheModel::completion_count(self : AssetCacheModel) -> Int32 {
  self.completion_count.val
}

///|
/// Run queued publish work.
pub fn AssetCacheModel::run_until_parked(self : AssetCacheModel) -> Unit {
  for source in self.pending.keys().collect() {
    let result = self.pending[source]
    match self.entries.get(source) {
      Some(AssetLoading(_)) => self.entries[source] = AssetLoaded(result)
      _ => ()
    }
    self.pending.remove(source)
  }
}

///|
/// Fetch after publish; existing loaded values are returned.
pub fn AssetCacheModel::get(
  self : AssetCacheModel,
  source : Int32,
) -> AssetResult? {
  self.fetch(source)
}

///|
pub fn AssetCacheModel::remove(self : AssetCacheModel, source : Int32) -> Unit {
  self.entries.remove(source)
  self.pending.remove(source)
}

///|
pub fn AssetCacheModel::has(self : AssetCacheModel, source : Int32) -> Bool {
  self.entries.contains(source)
}

///|
/// A cached load with observing entities.
pub struct CachedLoadModel {
  priv loaded : Ref[AssetResult?]
  priv subscribers : Map[Int32, Bool]
  priv notifications : Map[Int32, Int32]
}

///|
pub fn CachedLoadModel::new() -> CachedLoadModel {
  { loaded: Ref(None), subscribers: Map([]), notifications: Map([]), }
}

///|
pub fn CachedLoadModel::get(self : CachedLoadModel) -> AssetResult? {
  self.loaded.val
}

///|
pub fn CachedLoadModel::use_by(
  self : CachedLoadModel,
  entity : Int32,
) -> AssetResult? {
  match self.loaded.val {
    Some(result) => Some(result)
    None => {
      self.subscribers[entity] = true
      None
    }
  }
}

///|
/// Complete the load; each observing entity is notified once.
pub fn CachedLoadModel::complete(
  self : CachedLoadModel,
  result : AssetResult,
) -> Unit {
  if self.loaded.val is Some(_) {
    return
  }
  self.loaded.val = Some(result)
  for entity in self.subscribers.keys().collect() {
    self.notifications[entity] = 1
  }
}

///|
pub fn CachedLoadModel::notifications(
  self : CachedLoadModel,
  entity : Int32,
) -> Int32 {
  match self.notifications.get(entity) {
    Some(count) => count
    None => 0
  }
}
