///|
#derive(FromJson)
struct EntityMapCase {
  id : String
  op : String
}

///|
fn sorted_ids(ids : Array[Int64]) -> Json {
  let sorted = ids.copy()
  sorted.sort()
  let unique : Array[Int64] = []
  for id in sorted {
    if unique.length() == 0 || unique[unique.length() - 1] != id {
      unique.push(id)
    }
  }
  Json::array(unique.map(fn(id) { Json::number(id.to_double()) }))
}

///|
fn dropped_values(dropped : Array[(Int32, Int64)]) -> Json {
  Json::array(dropped.map(fn(entry) { Json::number(entry.1.to_double()) }))
}

///|
fn run_entity_map(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : EntityMapCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "accessed_scopes" {
      let map = @core.EntityMap::new()
      let first_slot = map.reserve()
      let first = map.insert(first_slot, 1L)
      let second_slot = map.reserve()
      let second = map.insert(second_slot, 2L)
      map.clear_accessed()
      ignore(map.read(first))
      map.push_access_scope()
      ignore(map.read(first))
      map.push_access_scope()
      ignore(map.read(second))
      let inner = map.pop_access_scope()
      let outer = map.pop_access_scope()
      let taken = map.take_accessed()
      ignore(second.release())
      ignore(map.take_dropped())
      map.extend_accessed([first.id().value(), second.id().value()])
      let after_release = map.take_accessed()
      ignore(first.release())
      results[c.id] = Json::object({
        "inner": sorted_ids(inner),
        "outer": sorted_ids(outer),
        "taken": sorted_ids(taken),
        "after_release": sorted_ids(after_release),
      })
    } else if c.op == "slot_assignment" {
      let map = @core.EntityMap::new()
      let first = map.insert(map.reserve(), 1L)
      let second = map.insert(map.reserve(), 2L)
      ignore(first.release())
      ignore(second.release())
      let dropped = map.take_dropped()
      results[c.id] = Json::object({
        "len": Json::number(dropped.length().to_double()),
        "values": dropped_values(dropped),
      })
    } else if c.op == "weak_upgrade" {
      let map = @core.EntityMap::new()
      let handle = map.insert(map.reserve(), 1L)
      let weak = handle.downgrade()
      ignore(handle.release())
      let upgraded = weak.upgrade()
      let dropped = map.take_dropped()
      results[c.id] = Json::object({
        "upgrade_none": Json::boolean(upgraded is None),
        "len": Json::number(dropped.length().to_double()),
        "values": dropped_values(dropped),
      })
    } else if c.op == "no_leaks" {
      let map = @core.EntityMap::new()
      let pre_existing = map.insert(map.reserve(), 1L)
      let snapshot = map.leak_detector_snapshot()
      let temporary = map.insert(map.reserve(), 2L)
      ignore(temporary.release())
      ignore(map.take_dropped())
      let detected = map.has_new_leaks(snapshot)
      ignore(pre_existing.release())
      results[c.id] = Json::object({ "no_leaks": Json::boolean(!detected) })
    } else if c.op == "detects_leak" {
      let map = @core.EntityMap::new()
      let pre_existing = map.insert(map.reserve(), 1L)
      let snapshot = map.leak_detector_snapshot()
      let leaked = map.insert(map.reserve(), 2L)
      let detected = map.has_new_leaks(snapshot)
      ignore(pre_existing.release())
      ignore(leaked.release())
      results[c.id] = Json::object({ "detected": Json::boolean(detected) })
    } else {
      abort("unknown entity map scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
