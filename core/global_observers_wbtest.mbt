///|
test "observers skip subscriptions dropped by earlier callbacks" {
  let registry = GlobalObserverRegistry::new()
  let later_count = Ref(0)
  let later_ref : Ref[ObserverSubscription?] = Ref(None)
  ignore(
    registry.observe(fn() {
      match later_ref.val {
        Some(subscription) => subscription.unsubscribe()
        None => ()
      }
      later_ref.val = None
    }),
  )
  let later = registry.observe(fn() { later_count.val = later_count.val + 1 })
  later_ref.val = Some(later)
  registry.dispatch()
  assert_eq(later_count.val, 0)
}

///|
test "priority queue drains in priority order after close" {
  let queue : PriorityQueue[Int32] = PriorityQueue::new()
  ignore(queue.send(Low, 1))
  ignore(queue.send(High, 3))
  ignore(queue.send(Medium, 2))
  queue.close()
  assert_eq(queue.drain(), [3, 2, 1])
  assert_true(!queue.send(High, 4))
}
