import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import 'l10n.dart';
import 'theme.dart';
import 'ui.dart';

/// A point or direction in 3D: x right, y up, z towards the viewer.
@immutable
class V3 {
  const V3(this.x, this.y, this.z);
  final double x, y, z;

  V3 operator +(V3 o) => V3(x + o.x, y + o.y, z + o.z);
  V3 operator -(V3 o) => V3(x - o.x, y - o.y, z - o.z);
  V3 operator *(double k) => V3(x * k, y * k, z * k);
  double dot(V3 o) => x * o.x + y * o.y + z * o.z;
  V3 cross(V3 o) => V3(y * o.z - z * o.y, z * o.x - x * o.z, x * o.y - y * o.x);
  double get length => math.sqrt(x * x + y * y + z * z);
  V3 get unit {
    final l = length;
    return l < 1e-9 ? const V3(0, 0, 1) : this * (1 / l);
  }
}

/// Triangles over shared points, about one unit across.
class Mesh {
  Mesh(this.points, this.triangles);
  final List<V3> points;

  /// Three point indices per triangle, counter-clockwise seen from outside.
  final List<int> triangles;

  late final List<V3> smoothNormals = () {
    final n = List.filled(points.length, const V3(0, 0, 0));
    for (var t = 0; t + 2 < triangles.length; t += 3) {
      final [a, b, c] = [triangles[t], triangles[t + 1], triangles[t + 2]];
      final f = (points[b] - points[a]).cross(points[c] - points[a]);
      n[a] = n[a] + f;
      n[b] = n[b] + f;
      n[c] = n[c] + f;
    }
    return [for (final v in n) v.unit];
  }();

  double get lowest => points.fold(double.infinity, (m, p) => math.min(m, p.y));
}

/// The shapes to turn and light.
enum ModelShape {
  sphere('Sphere'),
  cube('Cube'),
  cylinder('Cylinder'),
  cone('Cone'),
  head('Head'),
  torus('Ring');

  const ModelShape(this.label);
  final String label;

  Mesh get mesh => _meshes[this] ??= switch (this) {
    ModelShape.sphere => _sphere(32, 20, (p) => p),
    ModelShape.cube => _box(),
    ModelShape.cylinder => _lathe([(0.0, -0.75), (0.55, -0.75), (0.55, 0.75), (0.0, 0.75)], 32),
    ModelShape.cone => _lathe([(0.0, -0.7), (0.6, -0.7), (0.0, 0.8)], 32),
    ModelShape.head => _head(),
    ModelShape.torus => _torus(),
  };
}

final _meshes = <ModelShape, Mesh>{};

Mesh _sphere(int lon, int lat, V3 Function(V3) shape) {
  final pts = <V3>[], tri = <int>[];
  for (var i = 0; i <= lat; i++) {
    final v = math.pi * i / lat;
    for (var j = 0; j <= lon; j++) {
      final u = 2 * math.pi * j / lon;
      pts.add(shape(V3(math.sin(v) * math.sin(u), math.cos(v), math.sin(v) * math.cos(u)) * 0.75));
    }
  }
  for (var i = 0; i < lat; i++) {
    for (var j = 0; j < lon; j++) {
      final a = i * (lon + 1) + j, b = a + lon + 1;
      tri.addAll([a, b, a + 1, a + 1, b, b + 1]);
    }
  }
  return Mesh(pts, tri);
}

/// Turns a profile of (radius, height) points round the up axis; each
/// profile edge gets its own points so edges stay sharp.
Mesh _lathe(List<(double, double)> profile, int n) {
  final pts = <V3>[], tri = <int>[];
  for (var k = 0; k + 1 < profile.length; k++) {
    final (r0, y0) = profile[k];
    final (r1, y1) = profile[k + 1];
    final base = pts.length;
    for (var j = 0; j <= n; j++) {
      final u = 2 * math.pi * j / n;
      pts
        ..add(V3(r0 * math.sin(u), y0, r0 * math.cos(u)))
        ..add(V3(r1 * math.sin(u), y1, r1 * math.cos(u)));
    }
    for (var j = 0; j < n; j++) {
      final a = base + j * 2;
      tri.addAll([a, a + 2, a + 1, a + 1, a + 2, a + 3]);
    }
  }
  return Mesh(pts, tri);
}

Mesh _box() {
  const s = 0.6;
  final pts = <V3>[], tri = <int>[];
  // Each face: its normal and two directions across it.
  const faces = [
    (V3(0, 0, 1), V3(1, 0, 0), V3(0, 1, 0)),
    (V3(0, 0, -1), V3(-1, 0, 0), V3(0, 1, 0)),
    (V3(1, 0, 0), V3(0, 0, -1), V3(0, 1, 0)),
    (V3(-1, 0, 0), V3(0, 0, 1), V3(0, 1, 0)),
    (V3(0, 1, 0), V3(1, 0, 0), V3(0, 0, -1)),
    (V3(0, -1, 0), V3(1, 0, 0), V3(0, 0, 1)),
  ];
  for (final (n, u, v) in faces) {
    final b = pts.length;
    for (final (a, c) in [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)]) {
      pts.add((n + u * a + v * c) * s);
    }
    tri.addAll([b, b + 1, b + 2, b, b + 2, b + 3]);
  }
  return Mesh(pts, tri);
}

Mesh _torus() {
  const n = 40, m = 18, big = 0.55, small = 0.22;
  final pts = <V3>[], tri = <int>[];
  for (var i = 0; i <= n; i++) {
    final u = 2 * math.pi * i / n;
    for (var j = 0; j <= m; j++) {
      final v = 2 * math.pi * j / m;
      final r = big + small * math.cos(v);
      pts.add(V3(r * math.cos(u), small * math.sin(v), r * math.sin(u)));
    }
  }
  for (var i = 0; i < n; i++) {
    for (var j = 0; j < m; j++) {
      final a = i * (m + 1) + j, b = a + m + 1;
      tri.addAll([a, a + 1, b, a + 1, b + 1, b]);
    }
  }
  return Mesh(pts, tri);
}

/// A simple head: skull, jaw, brow, eye sockets, nose, cheekbones and
/// chin, like a drawing-class model.
Mesh _head() {
  double bump(double x, double y, double w, double h) => math.exp(-(x * x) / (w * w) - (y * y) / (h * h));
  final head = _sphere(40, 30, (p) {
    final (ux, uy, uz) = (p.x / 0.75, p.y / 0.75, p.z / 0.75);
    var (x, y, z) = (ux * 0.74, uy, uz * 0.88);
    if (uy < 0) {
      // The jaw narrows to the chin; the back of the head tucks in over
      // the neck.
      final t = -uy;
      x *= 1 - 0.42 * math.pow(t, 1.6);
      y = uy * 1.18;
      z *= uz < 0 ? 1 - 0.55 * t : 1 - 0.18 * t;
    }
    if (uz > 0) {
      // A flatter face at the front.
      z = math.min(z, 0.7 + 0.1 * (1 - x.abs() * 2).clamp(0.0, 1.0)) * (0.9 + 0.1 * uz);
      final ax = x.abs();
      // Brow, eye sockets, cheekbones.
      z += 0.06 * bump(ax - 0.15, y - 0.2, 0.3, 0.06);
      z -= 0.1 * bump(ax - 0.24, y - 0.05, 0.12, 0.09) * uz;
      x += x.sign * 0.05 * bump(ax - 0.52, y + 0.1, 0.1, 0.16);
      // The nose: a wedge, wider at the bottom.
      if (y < 0.14 && y > -0.36) {
        final along = (0.14 - y) / 0.5;
        final half = 0.04 + 0.09 * along;
        z += 0.2 * math.pow(along, 0.7) * math.exp(-(x * x) / (half * half)) * (1 - math.pow(along, 6)) * uz;
      }
      // Lips and chin.
      z += 0.035 * bump(x, y + 0.52, 0.16, 0.05) * uz;
      z += 0.05 * bump(x, y + 0.92, 0.2, 0.1) * uz;
    }
    return V3(x, y, z) * 0.62;
  });
  // A neck under it.
  final neck = _lathe([(0.0, -0.92), (0.24, -0.92), (0.25, -0.38), (0.0, -0.38)], 24);
  final pts = [...head.points, for (final p in neck.points) p + const V3(0, 0, -0.08)];
  final tri = [...head.triangles, for (final t in neck.triangles) t + head.points.length];
  return Mesh(pts, tri);
}

/// How the model looks.
enum ModelLook {
  smooth('Smooth'),
  planes('Planes'),
  twoTone('Light and shadow'),
  lines('Lines');

  const ModelLook(this.label);
  final String label;
}

/// Where the model is turned, and where the light comes from.
@immutable
class ModelView {
  const ModelView({
    this.shape = ModelShape.head,
    this.look = ModelLook.planes,
    this.yaw = -0.5,
    this.pitch = 0.15,
    this.zoom = 1,
    this.lightTurn = -0.8,
    this.lightHeight = 0.7,
    this.shadow = true,
  });
  final ModelShape shape;
  final ModelLook look;

  /// Turned round the up axis, and tipped towards the viewer (radians).
  final double yaw, pitch;
  final double zoom;

  /// The light's direction round the model and its height (radians).
  final double lightTurn, lightHeight;

  /// A shadow on the ground under the model.
  final bool shadow;

  ModelView copyWith({
    ModelShape? shape,
    ModelLook? look,
    double? yaw,
    double? pitch,
    double? zoom,
    double? lightTurn,
    double? lightHeight,
    bool? shadow,
  }) => ModelView(
    shape: shape ?? this.shape,
    look: look ?? this.look,
    yaw: yaw ?? this.yaw,
    pitch: (pitch ?? this.pitch).clamp(-1.4, 1.4),
    zoom: (zoom ?? this.zoom).clamp(0.4, 3.0),
    lightTurn: lightTurn ?? this.lightTurn,
    lightHeight: (lightHeight ?? this.lightHeight).clamp(-1.2, 1.5),
    shadow: shadow ?? this.shadow,
  );

  /// The light's direction, fixed to the model and its ground: turning
  /// the view walks round them, as round a still life.
  V3 get light {
    final c = math.cos(lightHeight);
    return V3(c * math.sin(lightTurn), math.sin(lightHeight), c * math.cos(lightTurn)).unit;
  }

  @override
  bool operator ==(Object other) =>
      other is ModelView &&
      other.shape == shape &&
      other.look == look &&
      other.yaw == yaw &&
      other.pitch == pitch &&
      other.zoom == zoom &&
      other.lightTurn == lightTurn &&
      other.lightHeight == lightHeight &&
      other.shadow == shadow;

  @override
  int get hashCode => Object.hash(shape, look, yaw, pitch, zoom, lightTurn, lightHeight, shadow);
}

/// Draws [view] into [size], the model in [base] colour, lit from the
/// view's light, with its shadow on the ground.
void paintModel(Canvas canvas, Size size, ModelView view, {Color base = const Color(0xFFD9D2C5)}) {
  final mesh = view.shape.mesh;
  final (cy, sy) = (math.cos(view.yaw), math.sin(view.yaw));
  final (cp, sp) = (math.cos(view.pitch), math.sin(view.pitch));
  V3 turn(V3 p) {
    final x = p.x * cy + p.z * sy, z = -p.x * sy + p.z * cy;
    return V3(x, p.y * cp - z * sp, p.y * sp + z * cp);
  }

  final scale = math.min(size.width, size.height) * 0.42 * view.zoom;
  final centre = Offset(size.width / 2, size.height * 0.52);
  const eye = 4.0;
  Offset project(V3 p) {
    final k = eye / (eye - p.z);
    return centre + Offset(p.x * k * scale, -p.y * k * scale);
  }

  final light = view.light;
  // The ground under the model, and the shadow cast on it.
  final floor = mesh.lowest;
  if (view.shadow && light.y > 0.08) {
    final shadow = <Offset>[];
    for (var t = 0; t + 2 < mesh.triangles.length; t += 3) {
      for (var k = 0; k < 3; k++) {
        final p = mesh.points[mesh.triangles[t + k]];
        final d = (p.y - floor) / light.y;
        shadow.add(project(turn(V3(p.x - light.x * d, floor, p.z - light.z * d))));
      }
    }
    canvas.saveLayer(Offset.zero & size, Paint()..color = const Color(0x40000000));
    canvas.drawVertices(
      ui.Vertices(ui.VertexMode.triangles, shadow),
      BlendMode.srcOver,
      Paint()..color = const Color(0xFF000000),
    );
    canvas.restore();
  }

  final turned = [for (final p in mesh.points) turn(p)];
  final normals = mesh.smoothNormals;
  double lit(V3 n) {
    final d = n.dot(light);
    return switch (view.look) {
      // A crisp line between light and shadow.
      ModelLook.twoTone => 0.3 + 0.62 * ((d + 0.04) / 0.08).clamp(0.0, 1.0),
      // Light, a little fill in the shadows from light bouncing back.
      _ => 0.25 + 0.75 * math.max(0.0, d) + 0.06 * math.max(0.0, -d),
    };
  }

  Color shade(double k) => Color.fromARGB(
    255,
    (base.r * 255 * k).round().clamp(0, 255),
    (base.g * 255 * k).round().clamp(0, 255),
    (base.b * 255 * k).round().clamp(0, 255),
  );

  // Far triangles first.
  final order = <int>[];
  for (var t = 0; t + 2 < mesh.triangles.length; t += 3) {
    final [a, b, c] = [mesh.triangles[t], mesh.triangles[t + 1], mesh.triangles[t + 2]];
    // Skip triangles facing away.
    final pa = project(turned[a]), pb = project(turned[b]), pc = project(turned[c]);
    final area = (pb.dx - pa.dx) * (pc.dy - pa.dy) - (pb.dy - pa.dy) * (pc.dx - pa.dx);
    if (area >= 0) continue;
    order.add(t);
  }
  double depth(int t) =>
      turned[mesh.triangles[t]].z + turned[mesh.triangles[t + 1]].z + turned[mesh.triangles[t + 2]].z;
  order.sort((a, b) => depth(a).compareTo(depth(b)));

  final pos = Float32List(order.length * 6);
  final colors = Int32List(order.length * 3);
  final line = view.look == ModelLook.lines;
  for (var i = 0; i < order.length; i++) {
    final t = order[i];
    final ids = [mesh.triangles[t], mesh.triangles[t + 1], mesh.triangles[t + 2]];
    final flat = (mesh.points[ids[1]] - mesh.points[ids[0]]).cross(mesh.points[ids[2]] - mesh.points[ids[0]]).unit;
    for (var k = 0; k < 3; k++) {
      final p = project(turned[ids[k]]);
      pos[i * 6 + k * 2] = p.dx;
      pos[i * 6 + k * 2 + 1] = p.dy;
      final n = view.look == ModelLook.planes ? flat : normals[ids[k]];
      colors[i * 3 + k] = (line ? const Color(0xFFF7F4EC) : shade(lit(n))).toARGB32();
    }
  }
  if (!line) {
    canvas.drawVertices(ui.Vertices.raw(ui.VertexMode.triangles, pos, colors: colors), BlendMode.dst, Paint());
    return;
  }
  // Lines: each triangle hides the lines behind it.
  final paper = Paint()..color = const Color(0xFFF7F4EC);
  final ink = Paint()
    ..color = const Color(0xFF2A2A30)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8;
  for (var i = 0; i < order.length; i++) {
    final tri = Path()
      ..addPolygon([for (var k = 0; k < 3; k++) Offset(pos[i * 6 + k * 2], pos[i * 6 + k * 2 + 1])], true);
    canvas
      ..drawPath(tri, paper)
      ..drawPath(tri, ink);
  }
}

/// The view drawn as straight RGBA, [side] pixels square, see-through
/// round the model: to place on the drawing.
Future<({Uint8List rgba, int width, int height})> renderModel(ModelView view, int side) async {
  final rec = ui.PictureRecorder();
  paintModel(Canvas(rec), Size.square(side.toDouble()), view);
  final img = await rec.endRecording().toImage(side, side);
  final data = await img.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  img.dispose();
  return (rgba: data!.buffer.asUint8List(), width: side, height: side);
}

class _ModelPainter extends CustomPainter {
  _ModelPainter(this.view);
  final ModelView view;

  @override
  void paint(Canvas canvas, Size size) => paintModel(canvas, size, view);

  @override
  bool shouldRepaint(_ModelPainter old) => old.view != view;
}

/// A floating window with a model to turn and light, to copy angles and
/// light from.
class Model3DWindow extends StatefulWidget {
  const Model3DWindow({super.key, required this.area, required this.onClose, required this.onPlace});

  /// Where the window may go.
  final Rect area;
  final VoidCallback onClose;

  /// Puts the current view on the drawing as a new layer.
  final ValueChanged<ModelView> onPlace;

  @override
  State<Model3DWindow> createState() => Model3DWindowState();
}

class Model3DWindowState extends State<Model3DWindow> {
  ModelView view = const ModelView();
  bool _lighting = false;
  Offset? _at;
  double? _width;
  double _zoomStart = 1;

  static const _head = 40.0;

  void _drag(Offset d) {
    setState(() {
      view = _lighting
          ? view.copyWith(lightTurn: view.lightTurn + d.dx * 0.012, lightHeight: view.lightHeight - d.dy * 0.012)
          : view.copyWith(yaw: view.yaw + d.dx * 0.012, pitch: view.pitch + d.dy * 0.012);
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final area = widget.area;
    final width = (_width ?? (area.width * 0.3).clamp(220.0, 360.0)).clamp(200.0, area.width - 16);
    final height = width.clamp(160.0, area.height * 0.7 - _head * 2);
    final at = _at ?? Offset(area.left + 16, area.top + 16);
    final left = at.dx.clamp(area.left, area.right - width);
    final top = at.dy.clamp(area.top, area.bottom - height - _head * 2);
    Widget tool(String icon, String label, VoidCallback onPressed, {bool selected = false}) =>
        ToolButton(icon: icon, label: tr(label), size: 36, iconSize: 18, selected: selected, onPressed: onPressed);
    return Positioned(
      left: left,
      top: top,
      width: width,
      height: height + _head * 2,
      child: Semantics(
        container: true,
        label: tr('3D reference'),
        child: DecoratedBox(
          decoration: BoxDecoration(color: c.bar, borderRadius: BorderRadius.circular(14), boxShadow: c.shadows),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onPanUpdate: (d) => setState(() => _at = Offset(left, top) + d.delta),
                  child: SizedBox(
                    height: _head,
                    child: Row(
                      children: [
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            tr('3D reference'),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                        ),
                        tool(
                          'sun',
                          'Move the light',
                          () => setState(() => _lighting = !_lighting),
                          selected: _lighting,
                        ),
                        tool('image', 'Place on the drawing', () => widget.onPlace(view)),
                        tool('close', 'Close the 3D reference', widget.onClose),
                        const SizedBox(width: 2),
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Listener(
                        onPointerSignal: (e) {
                          if (e is PointerScrollEvent) {
                            setState(
                              () => view = view.copyWith(zoom: view.zoom * (e.scrollDelta.dy > 0 ? 0.92 : 1.08)),
                            );
                          }
                        },
                        child: GestureDetector(
                          key: const Key('model view'),
                          onScaleStart: (_) => _zoomStart = view.zoom,
                          onScaleUpdate: (d) {
                            if (d.pointerCount > 1) {
                              setState(() => view = view.copyWith(zoom: _zoomStart * d.scale));
                            } else {
                              _drag(d.focalPointDelta);
                            }
                          },
                          child: ColoredBox(
                            color: c.raise,
                            child: CustomPaint(painter: _ModelPainter(view)),
                          ),
                        ),
                      ),
                      Positioned(
                        left: 8,
                        top: 6,
                        child: Text(
                          tr(_lighting ? 'Drag to move the light' : 'Drag to turn'),
                          style: TextStyle(fontSize: 11, color: c.text2),
                        ),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        width: 32,
                        height: 32,
                        child: Semantics(
                          label: tr('Resize the 3D reference'),
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onPanUpdate: (d) => setState(() => _width = width + d.delta.dx),
                            child: const SizedBox.expand(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  height: _head,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                    children: [
                      for (final s in ModelShape.values)
                        _Chip(
                          s.label,
                          selected: view.shape == s,
                          onTap: () => setState(() => view = view.copyWith(shape: s)),
                        ),
                      const SizedBox(width: 10),
                      for (final l in ModelLook.values)
                        _Chip(
                          l.label,
                          selected: view.look == l,
                          onTap: () => setState(() => view = view.copyWith(look: l)),
                        ),
                      const SizedBox(width: 10),
                      _Chip(
                        'Shadow',
                        selected: view.shadow,
                        onTap: () => setState(() => view = view.copyWith(shadow: !view.shadow)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label, {required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: Material(
        color: selected ? c.text : c.raise,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Text(tr(label), style: TextStyle(fontSize: 12, color: selected ? c.bar : c.text)),
          ),
        ),
      ),
    );
  }
}
