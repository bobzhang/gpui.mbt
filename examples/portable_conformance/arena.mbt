///|
#derive(FromJson)
struct ArenaCase {
  id : String
  op : String
}

///|
fn arena_read(entry : @core.ArenaRef) -> Int64 {
  match entry.read() {
    Ok(value) => value
    Err(_) => abort("unexpected invalid arena ref")
  }
}

///|
fn run_arena(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : ArenaCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "basic" {
      let arena = @core.Arena::new(1024)
      let a = arena.alloc(8, 8, 1L, None)
      let b = arena.alloc(4, 4, 2L, None)
      let c_ref = arena.alloc(2, 2, 3L, None)
      let d = arena.alloc(1, 1, 4L, None)
      let first = [
        Json::number(arena_read(a).to_double()),
        Json::number(arena_read(b).to_double()),
        Json::number(arena_read(c_ref).to_double()),
        Json::number(arena_read(d).to_double()),
      ]
      arena.clear()
      let e = arena.alloc(8, 8, 5L, None)
      let f = arena.alloc(4, 4, 6L, None)
      let g = arena.alloc(2, 2, 7L, None)
      let h = arena.alloc(1, 1, 8L, None)
      let second = [
        Json::number(arena_read(e).to_double()),
        Json::number(arena_read(f).to_double()),
        Json::number(arena_read(g).to_double()),
        Json::number(arena_read(h).to_double()),
      ]
      let dropped = Ref(false)
      ignore(arena.alloc(1, 1, 0L, Some(fn() { dropped.val = true })))
      arena.clear()
      results[c.id] = Json::object({
        "first": Json::array(first),
        "second": Json::array(second),
        "dropped": Json::boolean(dropped.val),
      })
    } else if c.op == "grow" {
      let arena = @core.Arena::new(8)
      ignore(arena.alloc(8, 8, 1L, None))
      ignore(arena.alloc(8, 8, 2L, None))
      let first = arena.capacity()
      ignore(arena.alloc(4, 4, 3L, None))
      ignore(arena.alloc(4, 4, 4L, None))
      let second = arena.capacity()
      results[c.id] = Json::object({
        "first": Json::number(first.to_double()),
        "second": Json::number(second.to_double()),
      })
    } else if c.op == "alignment" {
      let arena = @core.Arena::new(256)
      let x1 = arena.alloc(1, 1, 1L, None)
      let x2 = arena.alloc(2, 2, 2L, None)
      let x3 = arena.alloc(4, 4, 3L, None)
      let x4 = arena.alloc(8, 8, 4L, None)
      let x5 = arena.alloc(8, 8, 5L, None)
      results[c.id] = Json::object({
        "values": Json::array([
          Json::number(arena_read(x1).to_double()),
          Json::number(arena_read(x2).to_double()),
          Json::number(arena_read(x3).to_double()),
          Json::number(arena_read(x4).to_double()),
          Json::number(arena_read(x5).to_double()),
        ]),
        "x1_aligned": Json::boolean(x1.alignment_offset(1) == 0),
        "x2_aligned": Json::boolean(x2.alignment_offset(2) == 0),
      })
    } else if c.op == "use_after_clear" {
      let arena = @core.Arena::new(16)
      let value = arena.alloc(8, 8, 1L, None)
      arena.clear()
      let rejected = match value.read() {
        Ok(_) => false
        Err(_) => true
      }
      results[c.id] = Json::object({ "rejected": Json::boolean(rejected) })
    } else if c.op == "deferred_clear" {
      let drops = Ref(0)
      let arena = @core.Arena::new(1024)
      arena.begin_scope()
      let outer = arena.alloc(8, 8, 42L, None)
      ignore(arena.alloc(1, 1, 0L, Some(fn() { drops.val = drops.val + 1 })))
      arena.begin_scope()
      let inner = arena.alloc(8, 8, 7L, None)
      ignore(arena.alloc(1, 1, 0L, Some(fn() { drops.val = drops.val + 1 })))
      ignore(arena.end_scope())
      arena.clear()
      let outer_value = arena_read(outer)
      let inner_value = arena_read(inner)
      let drops_deferred = drops.val
      ignore(arena.end_scope())
      arena.clear()
      results[c.id] = Json::object({
        "outer": Json::number(outer_value.to_double()),
        "inner": Json::number(inner_value.to_double()),
        "drops_deferred": Json::number(drops_deferred.to_double()),
        "drops_final": Json::number(drops.val.to_double()),
      })
    } else if c.op == "immediate_clear" {
      let arena = @core.Arena::new(1024)
      let value = arena.alloc(8, 8, 1L, None)
      let before = arena_read(value)
      arena.clear()
      results[c.id] = Json::object({
        "before": Json::number(before.to_double()),
        "valid_after": Json::boolean(value.valid()),
      })
    } else if c.op == "unbalanced_scope" {
      let arena = @core.Arena::new(1024)
      arena.begin_scope()
      let first_ok = match arena.end_scope() {
        Ok(_) => true
        Err(_) => false
      }
      let second_rejected = match arena.end_scope() {
        Ok(_) => false
        Err(_) => true
      }
      results[c.id] = Json::object({
        "first_ok": Json::boolean(first_ok),
        "second_rejected": Json::boolean(second_rejected),
      })
    } else {
      abort("unknown arena scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
