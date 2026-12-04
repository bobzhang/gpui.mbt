///|
#derive(FromJson)
struct PaintSceneCase {
  id : String
  op : String
}

///|
fn plabels(scene : @scene.PaintScene) -> Json {
  Json::array(scene.batch_labels().map(fn(label) { Json::string(label) }))
}

///|
fn pxs(values : Array[Double]) -> Json {
  Json::array(values.map(fn(value) { Json::number(value) }))
}

///|
fn run_paint_scene(rows : Array[Json]) -> Unit {
  let results : Map[String, Json] = Map([])
  for row in rows {
    let c : PaintSceneCase = try! @json.from_json(row)
    guard !results.contains(c.id) else { abort("duplicate case id: \{c.id}") }
    if c.op == "layer_native" {
      let scene = @scene.PaintScene::new()
      scene.push_layer()
      scene.insert_quad(0.0)
      scene.insert_native_view(1, 1, 0.0)
      scene.insert_quad(0.0)
      scene.insert_quad(20.0)
      scene.pop_layer()
      scene.finish()
      results[c.id] = Json::object({ "labels": plabels(scene) })
    } else if c.op == "native_dedup" {
      let scene = @scene.PaintScene::new()
      scene.insert_underline(0.0)
      scene.insert_quad(0.0)
      scene.insert_native_view(1, 1, 0.0)
      scene.insert_native_view(1, 2, 20.0)
      scene.finish()
      results[c.id] = Json::object({ "native_xs": pxs(scene.native_view_xs()) })
    } else if c.op == "layers" {
      let first = @scene.PaintScene::new()
      first.insert_quad(0.0)
      first.push_layer()
      first.insert_underline(0.0)
      first.insert_underline(5.0)
      first.pop_layer()
      first.insert_quad(5.0)
      first.finish()
      let second = @scene.PaintScene::new()
      second.push_layer()
      second.insert_underline(0.0)
      second.pop_layer()
      second.push_layer()
      second.insert_quad(5.0)
      second.pop_layer()
      second.finish()
      results[c.id] = Json::object({
        "first": plabels(first),
        "second": plabels(second),
      })
    } else if c.op == "nested" {
      let first = @scene.PaintScene::new()
      first.push_layer()
      first.insert_underline(0.0)
      first.push_layer()
      first.insert_quad(5.0)
      first.pop_layer()
      first.insert_underline(5.0)
      first.pop_layer()
      first.finish()
      let second = @scene.PaintScene::new()
      second.push_layer()
      second.insert_quad(0.0)
      second.push_layer()
      second.insert_quad(5.0)
      second.pop_layer()
      second.insert_quad(8.0)
      second.pop_layer()
      second.finish()
      let third = @scene.PaintScene::new()
      third.push_layer()
      third.push_layer()
      third.insert_underline(0.0)
      third.pop_layer()
      third.pop_layer()
      third.push_layer()
      third.insert_quad(5.0)
      third.pop_layer()
      third.finish()
      results[c.id] = Json::object({
        "first": plabels(first),
        "second": plabels(second),
        "second_quads": pxs(second.quad_xs()),
        "third": plabels(third),
      })
    } else {
      abort("unknown paint scene scenario in \{c.id}")
    }
  }
  println(Json::object(results).stringify())
}
