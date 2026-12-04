///|
#derive(FromJson)
struct PlatformAtlasCase {
  id : String
  op : String
}

///|
fn run_platform_atlas(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : PlatformAtlasCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "inserts" {
      let backend = @platform.RecordingAtlasBackend::new()
      let state = @platform.AtlasState::new(backend)
      let key = @platform.Image(1)
      let none_result = state.get_or_insert_with(key, fn() { Ok(false) })
      let builder_error = state.get_or_insert_with(key, fn() {
        Err("builder failed")
      })
      let insert_calls_after_builder = backend.insert_calls()
      backend.set_fail_next_insert(true)
      let backend_error = state.get_or_insert_with(key, fn() { Ok(true) })
      let not_cached_after_backend = !state.contains(key)
      let insert_calls_after_backend = backend.insert_calls()
      let inserted = state.get_or_insert_with(key, fn() { Ok(true) })
      let builder_called = Ref(false)
      let cache_hit = state.get_or_insert_with(key, fn() {
        builder_called.val = true
        Ok(true)
      })
      let tile = match inserted {
        Ok(Some(tile)) => tile
        _ => abort("expected inserted tile")
      }
      let cached = match cache_hit {
        Ok(Some(tile)) => tile
        _ => abort("expected cached tile")
      }
      results[c.id] = Json::object({
        "none_result": Json::boolean(none_result is Ok(None)),
        "builder_error": Json::boolean(builder_error is Err(_)),
        "not_cached": Json::boolean(not_cached_after_backend),
        "insert_calls_after_builder": Json::number(
          insert_calls_after_builder.to_double(),
        ),
        "backend_error": Json::boolean(backend_error is Err(_)),
        "insert_calls_after_backend": Json::number(
          insert_calls_after_backend.to_double(),
        ),
        "tile_kind": Json::boolean(tile.kind() == key.texture_kind()),
        "cache_hit_same": Json::boolean(cached == tile),
        "builder_not_called": Json::boolean(!builder_called.val),
        "contains": Json::boolean(state.contains(key)),
        "insert_calls_final": Json::number(backend.insert_calls().to_double()),
      })
    } else if c.op == "remove_clear" {
      let backend = @platform.RecordingAtlasBackend::new()
      let state = @platform.AtlasState::new(backend)
      let key = @platform.Image(1)
      let other_key = @platform.Image(2)
      let tile = match state.get_or_insert_with(key, fn() { Ok(true) }) {
        Ok(Some(tile)) => tile
        _ => abort("expected tile")
      }
      ignore(state.get_or_insert_with(other_key, fn() { Ok(true) }))
      state.remove(key)
      state.remove(key)
      let contains_key = state.contains(key)
      let contains_other = state.contains(other_key)
      let removed_once = backend.removed_tiles()
      let reset_calls = Ref(0)
      state.clear(fn() { reset_calls.val = reset_calls.val + 1 })
      results[c.id] = Json::object({
        "contains_key": Json::boolean(contains_key),
        "contains_other": Json::boolean(contains_other),
        "removed_once": Json::number(removed_once.length().to_double()),
        "removed_tile": Json::boolean(
          removed_once.length() == 1 && removed_once[0] == tile,
        ),
        "reset_calls": Json::number(reset_calls.val.to_double()),
        "contains_after_clear": Json::boolean(state.contains(other_key)),
        "removed_after_clear": Json::number(
          backend.removed_tiles().length().to_double(),
        ),
      })
    } else if c.op == "remove_where" {
      let backend = @platform.RecordingAtlasBackend::new()
      let state = @platform.AtlasState::new(backend)
      let key_one = @platform.Image(1)
      let key_two = @platform.Image(2)
      let key_three = @platform.Image(3)
      let tile_one = match
        state.get_or_insert_with(key_one, fn() { Ok(true) }) {
        Ok(Some(tile)) => tile
        _ => abort("expected tile")
      }
      ignore(state.get_or_insert_with(key_two, fn() { Ok(true) }))
      let tile_three = match
        state.get_or_insert_with(key_three, fn() { Ok(true) }) {
        Ok(Some(tile)) => tile
        _ => abort("expected tile")
      }
      state.remove_where(fn(key) {
        match key {
          @platform.Image(id) => id % 2 == 1
          _ => false
        }
      })
      let removed = backend.removed_tiles()
      results[c.id] = Json::object({
        "key_one": Json::boolean(state.contains(key_one)),
        "key_two": Json::boolean(state.contains(key_two)),
        "key_three": Json::boolean(state.contains(key_three)),
        "removed": Json::number(removed.length().to_double()),
        "removed_tile_one": Json::boolean(removed.contains(tile_one)),
        "removed_tile_three": Json::boolean(removed.contains(tile_three)),
      })
    } else if c.op == "signal_coalesced" {
      let signal = @platform.PlatformFrameSignal::new(true)
      let first = match signal.capture(fn() { 100.0 }) {
        Some(value) => value
        None => abort("expected captured timestamp")
      }
      let empty = signal.take()
      signal.record(first + 16.0, @platform.LocalSchedule)
      signal.record(first, @platform.NativeCallback)
      signal.record(first + 32.0, @platform.LocalSchedule)
      let coalesced = match signal.take() {
        Some((at, source)) => at == first && source == @platform.NativeCallback
        None => false
      }
      let drained = signal.take()
      let next = first + 48.0
      signal.record(next, @platform.LocalSchedule)
      let next_taken = match signal.take() {
        Some((at, source)) => at == next && source == @platform.LocalSchedule
        None => false
      }
      results[c.id] = Json::object({
        "capture": Json::boolean(true),
        "empty": Json::boolean(empty is None),
        "coalesced": Json::boolean(coalesced),
        "drained": Json::boolean(drained is None),
        "next": Json::boolean(next_taken),
      })
    } else if c.op == "signal_disabled" {
      let signal = @platform.PlatformFrameSignal::new(false)
      let called = Ref(false)
      let captured = signal.capture(fn() {
        called.val = true
        100.0
      })
      signal.record(100.0, @platform.LocalSchedule)
      results[c.id] = Json::object({
        "capture_none": Json::boolean(captured is None),
        "closure_not_called": Json::boolean(!called.val),
        "take_none": Json::boolean(signal.take() is None),
      })
    } else {
      abort("unknown platform atlas scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
