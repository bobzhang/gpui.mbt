///|
#derive(FromJson)
struct BoundsCase {
  id : String
  a : (Double, Double, Double, Double)
  b : (Double, Double, Double, Double)
}

///|
#derive(FromJson)
struct PointCase {
  id : String
  a : (Double, Double, Double, Double)
  point : (Double, Double)
}

///|
#derive(FromJson)
struct PixelsCase {
  id : String
  token : String
}

///|
fn rect(values : (Double, Double, Double, Double)) -> @primitives.Rect {
  let (x, y, width, height) = values
  @primitives.Rect::new(x, y, width, height).unwrap()
}

///|
fn pixels_value(token : String) -> Double {
  match token {
    "f32::MAX" => 3.4028234663852886e38
    "f32::MIN" => -3.4028234663852886e38
    "INFINITY" => @double.infinity
    "NEG_INFINITY" => @double.neg_infinity
    "NAN" => @double.not_a_number
    _ => try! @string.parse_double(token)
  }
}

///|
fn coordinates(r : @primitives.Rect) -> Json {
  Json::array(
    [r.left(), r.top(), r.size().width(), r.size().height()].map(v => {
      Json::number(v)
    }),
  )
}

///|
fn main {
  guard @env.args() is [.., family, input] else {
    abort("expected family and JSON array")
  }
  let rows : Array[Json] = try! @json.from_json(@json.parse(input))
  let results : Map[String, Json] = Map([])
  for row in rows {
    let (id, value) = match family {
      "pixels-to-i32" => {
        let c : PixelsCase = try! @json.from_json(row)
        (c.id, Json::number(pixels_value(c.token).to_int().to_double()))
      }
      "bounds-contains" => {
        let c : PointCase = try! @json.from_json(row)
        let (x, y) = c.point
        (
          c.id,
          Json::boolean(
            rect(c.a).contains_pointer(@primitives.Point::new(x, y).unwrap()),
          ),
        )
      }
      "bounds-intersects" | "bounds-join" => {
        let c : BoundsCase = try! @json.from_json(row)
        let a = rect(c.a)
        let b = rect(c.b)
        (
          c.id,
          if family == "bounds-intersects" {
            Json::boolean(a.intersects(b))
          } else {
            Json::object({
              "join": coordinates(a.join(b).unwrap()),
              "union": coordinates(a.union(b).unwrap()),
            })
          },
        )
      }
      _ => abort("unknown family: \{family}")
    }
    guard !results.contains(id) else { abort("duplicate case id: \{id}") }
    results[id] = value
  }
  println(Json::object(results).stringify())
}
