///|
/// A primitive kind in the layered paint scene.
#derive(Eq)
pub(all) enum PaintPrimitiveKind {
  PaintShadow
  PaintQuad
  PaintPath
  PaintUnderline
  PaintMonochromeSprite
  PaintSubpixelSprite
  PaintPolychromeSprite
  PaintSurface
  PaintNativeView
}

///|
fn paint_kind_rank(kind : PaintPrimitiveKind) -> Int32 {
  match kind {
    PaintShadow => 0
    PaintQuad => 1
    PaintPath => 2
    PaintUnderline => 3
    PaintMonochromeSprite => 4
    PaintSubpixelSprite => 5
    PaintPolychromeSprite => 6
    PaintSurface => 7
    PaintNativeView => 8
  }
}

///|
fn paint_max_shared_kind(kind : PaintPrimitiveKind) -> PaintPrimitiveKind {
  match kind {
    PaintMonochromeSprite => PaintUnderline
    PaintSubpixelSprite => PaintMonochromeSprite
    PaintPolychromeSprite => PaintSubpixelSprite
    other => other
  }
}

///|
fn paint_kind_to_bounds_kind(kind : PaintPrimitiveKind) -> BoundsTreeKind {
  match kind {
    PaintShadow => Shadow
    PaintQuad => Quad
    PaintPath => Path
    PaintUnderline => Underline
    PaintMonochromeSprite => MonochromeSprite
    PaintSubpixelSprite => SubpixelSprite
    PaintPolychromeSprite => PolychromeSprite
    PaintSurface => Surface
    PaintNativeView => NativeView
  }
}

///|
fn paint_rank_to_kind(rank : Int32) -> PaintPrimitiveKind {
  match rank {
    0 => PaintShadow
    1 => PaintQuad
    2 => PaintPath
    3 => PaintUnderline
    4 => PaintMonochromeSprite
    5 => PaintSubpixelSprite
    6 => PaintPolychromeSprite
    7 => PaintSurface
    _ => PaintNativeView
  }
}

///|
priv struct PaintPrimitive {
  kind : PaintPrimitiveKind
  bounds : TreeBounds
  x : Double
  native_id : Int32
  hitbox : Int32
}

///|
priv enum PaintOperation {
  PaintPrimitiveOp(PaintPrimitive)
  PaintStartLayer
  PaintEndLayer
}

///|
priv struct PaintLayer {
  primitives : Array[PaintPrimitive]
  bounds : Ref[TreeBounds?]
  max_kind : Ref[Int32]
  max_shared_kind : Ref[Int32]
  has_native_view : Ref[Bool]
}

///|
fn empty_paint_layer() -> PaintLayer {
  {
    primitives: [],
    bounds: Ref(None),
    max_kind: Ref(0),
    max_shared_kind: Ref(8),
    has_native_view: Ref(false),
  }
}

///|
/// A layered paint scene with primitive-bound ordering and native-view
/// splitting.
pub struct PaintScene {
  priv quads : Array[(Int32, Int32, Double)]
  priv underlines : Array[(Int32, Int32, Double)]
  priv native_views : Array[(Int32, Int32, Double, Int32, Int32)]
  priv paint_operations : Array[PaintOperation]
  priv layer_stack : Array[Int32]
  priv layers : Array[PaintLayer]
  priv bounds_store : TreeBoundsStore
  priv next_sequence : Ref[Int32]
}

///|
pub fn PaintScene::new() -> PaintScene {
  {
    quads: [],
    underlines: [],
    native_views: [],
    paint_operations: [],
    layer_stack: [],
    layers: [],
    bounds_store: TreeBoundsStore::new(),
    next_sequence: Ref(0),
  }
}

///|
fn paint_bounds(x : Double) -> TreeBounds {
  TreeBounds::new(x, 0.0, 10.0, 10.0)
}

///|
fn PaintScene::push_primitive(
  self : PaintScene,
  primitive : PaintPrimitive,
  order : Int32,
) -> Unit {
  let sequence = self.next_sequence.val
  self.next_sequence.val = self.next_sequence.val + 1
  match primitive.kind {
    PaintQuad => self.quads.push((order, sequence, primitive.x))
    PaintUnderline => self.underlines.push((order, sequence, primitive.x))
    PaintNativeView =>
      self.native_views.push(
        (order, sequence, primitive.x, primitive.native_id, primitive.hitbox),
      )
    _ => ()
  }
}

///|
pub fn PaintScene::push_layer(self : PaintScene) -> Unit {
  self.layer_stack.push(self.layers.length())
  self.layers.push(empty_paint_layer())
  self.paint_operations.push(PaintStartLayer)
}

///|
pub fn PaintScene::pop_layer(self : PaintScene) -> Unit {
  ignore(self.layer_stack.pop())
  if self.layer_stack.length() == 0 {
    while self.layers.length() > 0 {
      let layer = self.layers.remove(0)
      self.insert_layer(layer)
    }
  }
  self.paint_operations.push(PaintEndLayer)
}

///|
fn PaintScene::insert_layer(self : PaintScene, layer : PaintLayer) -> Unit {
  if layer.primitives.length() == 0 {
    return
  }
  if layer.has_native_view.val {
    let part : Array[PaintPrimitive] = []
    for primitive in layer.primitives {
      if primitive.kind == PaintNativeView {
        self.insert_layer_part(part.copy())
        part.clear()
        self.insert_layer_part([primitive])
      } else {
        part.push(primitive)
      }
    }
    self.insert_layer_part(part)
    return
  }
  self.insert_layer_part(layer.primitives)
}

///|
fn PaintScene::insert_layer_part(
  self : PaintScene,
  primitives : Array[PaintPrimitive],
) -> Unit {
  if primitives.length() == 0 {
    return
  }
  let mut bounds = primitives[0].bounds
  let mut max_kind = paint_kind_rank(primitives[0].kind)
  let mut max_shared = paint_kind_rank(
    paint_max_shared_kind(primitives[0].kind),
  )
  for index in 1..<primitives.length() {
    let primitive = primitives[index]
    bounds = bounds.union(primitive.bounds)
    let rank = paint_kind_rank(primitive.kind)
    if rank > max_kind {
      max_kind = rank
    }
    let shared = paint_kind_rank(paint_max_shared_kind(primitive.kind))
    if shared < max_shared {
      max_shared = shared
    }
  }
  let order = self.bounds_store.insert(
    bounds,
    paint_kind_to_bounds_kind(paint_rank_to_kind(max_kind)),
    paint_kind_to_bounds_kind(paint_rank_to_kind(max_shared)),
  )
  for primitive in primitives {
    self.push_primitive(primitive, order)
  }
}

///|
fn PaintScene::insert_at_layer(
  self : PaintScene,
  primitive : PaintPrimitive,
) -> Unit {
  let index = self.layer_stack[self.layer_stack.length() - 1]
  let layer = self.layers[index.to_int()]
  let rank = paint_kind_rank(primitive.kind)
  if rank > layer.max_kind.val {
    layer.max_kind.val = rank
  }
  let shared = paint_kind_rank(paint_max_shared_kind(primitive.kind))
  if shared < layer.max_shared_kind.val {
    layer.max_shared_kind.val = shared
  }
  layer.bounds.val = Some(
    match layer.bounds.val {
      Some(bounds) => bounds.union(primitive.bounds)
      None => primitive.bounds
    },
  )
  if primitive.kind == PaintNativeView {
    layer.has_native_view.val = true
  }
  layer.primitives.push(primitive)
}

///|
pub fn PaintScene::insert_quad(self : PaintScene, x : Double) -> Unit {
  let primitive = {
    kind: PaintQuad,
    bounds: paint_bounds(x),
    x,
    native_id: 0,
    hitbox: 0,
  }
  self.insert_primitive(primitive)
}

///|
pub fn PaintScene::insert_underline(self : PaintScene, x : Double) -> Unit {
  let primitive = {
    kind: PaintUnderline,
    bounds: paint_bounds(x),
    x,
    native_id: 0,
    hitbox: 0,
  }
  self.insert_primitive(primitive)
}

///|
pub fn PaintScene::insert_native_view(
  self : PaintScene,
  native_id : Int32,
  hitbox : Int32,
  x : Double,
) -> Unit {
  let primitive = {
    kind: PaintNativeView,
    bounds: paint_bounds(x),
    x,
    native_id,
    hitbox,
  }
  self.insert_primitive(primitive)
}

///|
fn PaintScene::insert_primitive(
  self : PaintScene,
  primitive : PaintPrimitive,
) -> Unit {
  if self.layer_stack.length() > 0 {
    self.insert_at_layer(primitive)
  } else {
    let order = self.bounds_store.insert(
      primitive.bounds,
      paint_kind_to_bounds_kind(primitive.kind),
      paint_kind_to_bounds_kind(paint_max_shared_kind(primitive.kind)),
    )
    self.push_primitive(primitive, order)
  }
  self.paint_operations.push(PaintPrimitiveOp(primitive))
}

///|
fn sort_quad_entries(
  entries : Array[(Int32, Int32, Double)],
) -> Array[(Int32, Int32, Double)] {
  let sorted = entries.copy()
  sorted.sort_by(fn(left, right) {
    if left.0 != right.0 {
      if left.0 < right.0 {
        -1
      } else {
        1
      }
    } else if left.1 < right.1 {
      -1
    } else if left.1 > right.1 {
      1
    } else {
      0
    }
  })
  sorted
}

///|
fn sort_third_entries(
  entries : Array[(Int32, Int32, Double, Int32, Int32)],
) -> Array[(Int32, Int32, Double, Int32, Int32)] {
  let sorted = entries.copy()
  sorted.sort_by(fn(left, right) {
    if left.0 != right.0 {
      if left.0 < right.0 {
        -1
      } else {
        1
      }
    } else if left.1 < right.1 {
      -1
    } else if left.1 > right.1 {
      1
    } else {
      0
    }
  })
  sorted
}

///|
pub fn PaintScene::finish(self : PaintScene) -> Unit {
  let quads = sort_quad_entries(self.quads)
  self.quads.clear()
  for entry in quads {
    self.quads.push(entry)
  }
  let underlines = sort_quad_entries(self.underlines)
  self.underlines.clear()
  for entry in underlines {
    self.underlines.push(entry)
  }
  let native_views = sort_third_entries(self.native_views)
  self.native_views.clear()
  for entry in native_views {
    self.native_views.push(entry)
  }
  // Keep only the first painted occurrence of each native view.
  let first_painted : Array[(Int32, Int32)] = []
  for operation in self.paint_operations {
    match operation {
      PaintPrimitiveOp(primitive) =>
        if primitive.kind == PaintNativeView {
          let pair = (primitive.native_id, primitive.hitbox)
          let mut seen = false
          for existing in first_painted {
            if existing.0 == primitive.native_id {
              seen = true
            }
          }
          if !seen {
            first_painted.push(pair)
          }
        }
      PaintStartLayer => ()
      PaintEndLayer => ()
    }
  }
  let kept : Array[(Int32, Int32, Double, Int32, Int32)] = []
  for entry in self.native_views {
    if first_painted.contains((entry.3, entry.4)) {
      kept.push(entry)
    }
  }
  self.native_views.clear()
  for entry in kept {
    self.native_views.push(entry)
  }
}

///|
/// The batch labels of the finished scene, where consecutive primitives of the
/// same kind form one batch.
pub fn PaintScene::batch_labels(self : PaintScene) -> Array[String] {
  let ordered : Array[PaintPrimitiveKind] = []
  let mut quad_index = 0
  let mut underline_index = 0
  let mut native_index = 0
  while quad_index < self.quads.length() ||
        underline_index < self.underlines.length() ||
        native_index < self.native_views.length() {
    let quad_key = if quad_index < self.quads.length() {
      Some(self.quads[quad_index].0)
    } else {
      None
    }
    let underline_key = if underline_index < self.underlines.length() {
      Some(self.underlines[underline_index].0)
    } else {
      None
    }
    let native_key = if native_index < self.native_views.length() {
      Some(self.native_views[native_index].0)
    } else {
      None
    }
    let mut best : Int32? = None
    for key in [quad_key, underline_key, native_key] {
      match key {
        Some(key) =>
          match best {
            None => best = Some(key)
            Some(current) => if key < current { best = Some(key) }
          }
        None => ()
      }
    }
    let key = match best {
      Some(key) => key
      None => break
    }
    if quad_key == Some(key) {
      ordered.push(PaintQuad)
      quad_index += 1
    } else if underline_key == Some(key) {
      ordered.push(PaintUnderline)
      underline_index += 1
    } else {
      ordered.push(PaintNativeView)
      native_index += 1
    }
  }
  let labels : Array[String] = []
  let mut index = 0
  while index < ordered.length() {
    let kind = ordered[index]
    let mut count = 1
    while index + count < ordered.length() && ordered[index + count] == kind {
      count += 1
    }
    let name = match kind {
      PaintQuad => "quads"
      PaintUnderline => "underlines"
      PaintNativeView => "native views"
      _ => "primitives"
    }
    labels.push("\{name} (\{count})")
    index += count
  }
  labels
}

///|
pub fn PaintScene::quad_xs(self : PaintScene) -> Array[Double] {
  self.quads.map(fn(entry) { entry.2 })
}

///|
pub fn PaintScene::native_view_xs(self : PaintScene) -> Array[Double] {
  self.native_views.map(fn(entry) { entry.2 })
}
