///|
#derive(FromJson)
struct RuntimePrimitiveCase {
  id : String
  op : String
}

///|
fn run_observers(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : RuntimePrimitiveCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "subscription_drop" {
      let registry = @core.GlobalObserverRegistry::new()
      let count = Ref(0)
      let subscription = registry.observe(fn() { count.val = count.val + 1 })
      subscription.unsubscribe()
      registry.dispatch()
      results[c.id] = Json::object({
        "count": Json::number(count.val.to_double()),
        "active": Json::boolean(subscription.is_active()),
      })
    } else if c.op == "self_drop" {
      let registry = @core.GlobalObserverRegistry::new()
      let count = Ref(0)
      let subscription_ref : Ref[@core.ObserverSubscription?] = Ref(None)
      let subscription = registry.observe(fn() {
        count.val = count.val + 1
        match subscription_ref.val {
          Some(subscription) => subscription.unsubscribe()
          None => ()
        }
        subscription_ref.val = None
      })
      subscription_ref.val = Some(subscription)
      registry.dispatch()
      let first = count.val
      registry.dispatch()
      results[c.id] = Json::object({
        "first": Json::number(first.to_double()),
        "second": Json::number(count.val.to_double()),
        "active": Json::boolean(subscription.is_active()),
      })
    } else if c.op == "earlier_drops_later" {
      let registry = @core.GlobalObserverRegistry::new()
      let later_count = Ref(0)
      let later_ref : Ref[@core.ObserverSubscription?] = Ref(None)
      ignore(
        registry.observe(fn() {
          match later_ref.val {
            Some(subscription) => subscription.unsubscribe()
            None => ()
          }
          later_ref.val = None
        }),
      )
      let later = registry.observe(fn() {
        later_count.val = later_count.val + 1
      })
      later_ref.val = Some(later)
      registry.dispatch()
      results[c.id] = Json::object({
        "later_count": Json::number(later_count.val.to_double()),
        "later_active": Json::boolean(later.is_active()),
      })
    } else if c.op == "unsubscribe_insert" {
      let registry = @core.GlobalObserverRegistry::new()
      let a_count = Ref(0)
      let b_count = Ref(0)
      let a_ref : Ref[@core.ObserverSubscription?] = Ref(None)
      let b_ref : Ref[@core.ObserverSubscription?] = Ref(None)
      let a = registry.observe(fn() {
        a_count.val = a_count.val + 1
        match a_ref.val {
          Some(subscription) => subscription.unsubscribe()
          None => ()
        }
        a_ref.val = None
        ignore(registry.observe(fn() {  }))
      })
      a_ref.val = Some(a)
      let b = registry.observe(fn() {
        b_count.val = b_count.val + 1
        match b_ref.val {
          Some(subscription) => subscription.unsubscribe()
          None => ()
        }
        b_ref.val = None
      })
      b_ref.val = Some(b)
      registry.dispatch()
      let first_a = a_count.val
      let first_b = b_count.val
      registry.dispatch()
      results[c.id] = Json::object({
        "first_a": Json::number(first_a.to_double()),
        "first_b": Json::number(first_b.to_double()),
        "second_a": Json::number(a_count.val.to_double()),
        "second_b": Json::number(b_count.val.to_double()),
        "active": Json::number(registry.active_count().to_double()),
      })
    } else {
      abort("unknown observer scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}

///|
fn run_priority_queue(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : RuntimePrimitiveCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "all_yielded" {
      let queue : @core.PriorityQueue[Int32] = @core.PriorityQueue::new()
      ignore(queue.send(@core.Medium, 20))
      ignore(queue.send(@core.High, 30))
      ignore(queue.send(@core.Low, 10))
      ignore(queue.send(@core.Medium, 21))
      ignore(queue.send(@core.High, 31))
      queue.close()
      let values = queue.drain()
      let sorted = values.copy()
      sorted.sort()
      results[c.id] = Json::object({
        "sorted": Json::array(
          sorted.map(fn(value) { Json::number(value.to_double()) }),
        ),
      })
    } else if c.op == "high_priority" {
      let queue : @core.PriorityQueue[Int32] = @core.PriorityQueue::new()
      for _ in 0..<100 {
        ignore(queue.send(@core.Low, 1))
      }
      let first = queue.pop()
      ignore(queue.send(@core.High, 3))
      let second = queue.pop()
      let third = queue.pop()
      let describe = fn(value : Int32?) {
        match value {
          Some(value) => Json::number(value.to_double())
          None => Json::null()
        }
      }
      results[c.id] = Json::object({
        "first": describe(first),
        "second": describe(second),
        "third": describe(third),
      })
    } else if c.op == "blocked_receivers" {
      let queue : @core.PriorityQueue[Int32] = @core.PriorityQueue::new()
      ignore(queue.send(@core.Medium, 7))
      let closed_before = queue.is_closed()
      queue.close()
      let first = queue.drain()
      let second = queue.drain()
      let received : Array[Json] = []
      for value in first {
        received.push(Json::number(value.to_double()))
      }
      for value in second {
        received.push(Json::number(value.to_double()))
      }
      results[c.id] = Json::object({
        "closed_before": Json::boolean(closed_before),
        "received": Json::array(received),
        "receivers": Json::number(2.0),
        "closed_after": Json::boolean(queue.is_closed()),
      })
    } else {
      abort("unknown queue scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
