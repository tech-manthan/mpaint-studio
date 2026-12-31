import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'l10n.dart';
import 'pad_link.dart' show PadHost, PadHostInfo;
import 'theme.dart';
import 'ui.dart';

/// Two people on one drawing over the same Wi-Fi, with no account and no
/// internet. One starts (the host) and shows a four-digit code; the other
/// joins with it and gets a copy of the drawing. From then on each side
/// sends what it does: strokes (whole, as each one ends), fills, new
/// layers, undo and redo. Anything else, such as moving or renaming
/// layers, filters and transforms, stays on the side that did it until the
/// one who joined asks for the host's drawing again (Sync).
abstract final class Together {
  static const port = 47822;
  static const discoveryPort = 47823;
  static const _ask = 'MPAINT-TOGETHER?';
  static const _answer = 'MPAINT-TOGETHER';

  /// The biggest message either side takes: a drawing file, or a long stroke.
  static const maxMessage = 256 << 20;
}

/// Something one side did, to do on the other.
sealed class TogetherOp {
  const TogetherOp();

  Map<String, Object?> toJson();

  static TogetherOp? fromJson(Object? j) {
    if (j is! Map) return null;
    int? i(String k) => j[k] is num ? (j[k] as num).toInt() : null;
    double? d(String k) => j[k] is num ? (j[k] as num).toDouble() : null;
    switch (j['t']) {
      case 'stroke':
        final p = j['p'], b = j['b'];
        if (p is! List || p.length % sampleStride != 0 || b is! Map) return null;
        final k = j['k'];
        return StrokeOp(
          layer: i('l') ?? 0,
          brush: BrushSettings.fromJson(b.cast<String, Object?>()),
          color: Color(i('c') ?? 0xFF000000),
          erase: j['e'] == true,
          smudge: j['m'] == true,
          wet: d('w'),
          cloneFrom: k is List && k.length == 2 && k.every((v) => v is num)
              ? Offset((k[0] as num).toDouble(), (k[1] as num).toDouble())
              : null,
          samples: Float32List.fromList([for (final v in p) v is num ? v.toDouble() : 0.0]),
        );
      case 'fill':
        return FillOp(
          layer: i('l') ?? 0,
          at: Offset(d('x') ?? 0, d('y') ?? 0),
          color: Color(i('c') ?? 0xFF000000),
          tolerance: (i('tol') ?? 32).clamp(0, 255),
          allLayers: j['all'] != false,
        );
      case 'layer':
        return LayerOp(i('i') ?? 1 << 30);
      case 'undo':
        return const HistoryOp(redo: false);
      case 'redo':
        return const HistoryOp(redo: true);
    }
    return null;
  }
}

/// A whole stroke. [layer] counts layers from the bottom.
class StrokeOp extends TogetherOp {
  const StrokeOp({
    required this.layer,
    required this.brush,
    required this.color,
    required this.samples,
    this.erase = false,
    this.smudge = false,
    this.wet,
    this.cloneFrom,
  });
  final int layer;
  final BrushSettings brush;
  final Color color;
  final bool erase, smudge;
  final double? wet;
  final Offset? cloneFrom;
  final Float32List samples;

  static num _r(double v) => v.isFinite ? (v * 1000).round() / 1000 : 0;

  @override
  Map<String, Object?> toJson() => {
    't': 'stroke',
    'l': layer,
    'b': brush.toJson(),
    'c': color.toARGB32(),
    if (erase) 'e': true,
    if (smudge) 'm': true,
    'w': ?wet,
    if (cloneFrom case final k?) 'k': [k.dx, k.dy],
    'p': [for (final v in samples) _r(v)],
  };
}

class FillOp extends TogetherOp {
  const FillOp({
    required this.layer,
    required this.at,
    required this.color,
    this.tolerance = 32,
    this.allLayers = true,
  });
  final int layer, tolerance;
  final Offset at;
  final Color color;
  final bool allLayers;

  @override
  Map<String, Object?> toJson() => {
    't': 'fill',
    'l': layer,
    'x': at.dx,
    'y': at.dy,
    'c': color.toARGB32(),
    'tol': tolerance,
    'all': allLayers,
  };
}

/// A new empty layer at [index] (bottom first).
class LayerOp extends TogetherOp {
  const LayerOp(this.index);
  final int index;

  @override
  Map<String, Object?> toJson() => {'t': 'layer', 'i': index};
}

class HistoryOp extends TogetherOp {
  const HistoryOp({required this.redo});
  final bool redo;

  @override
  Map<String, Object?> toJson() => {'t': redo ? 'redo' : 'undo'};
}

/// Listens to the canvas and turns what this side does into [TogetherOp]s.
/// While [muted], what the other side sent is being drawn, so it is not
/// sent back.
class TogetherRecorder extends MPaintEditListener {
  TogetherRecorder(this.canvas, this.send);
  final MPaintCanvas canvas;
  final void Function(TogetherOp op) send;
  bool muted = false;

  /// Runs when a stroke of this side ends, so the other side's waiting
  /// strokes can be drawn.
  VoidCallback? onStrokeDone;

  BrushSettings _brush = const BrushSettings();
  Color _color = const Color(0xFF000000);
  ({int layer, bool erase, bool smudge, double? wet, Offset? cloneFrom})? _stroke;
  final List<double> _samples = [];

  int _indexOf(int layer) => canvas.layers.indexWhere((l) => l.id == layer);

  @override
  void brushChanged(BrushSettings brush) {
    if (!muted) _brush = brush;
  }

  @override
  void colorChanged(Color color) {
    if (!muted) _color = color;
  }

  @override
  void strokeBegan({required int layer, required bool erase, required bool smudge, Offset? cloneFrom, double? wet}) {
    if (muted) return;
    _stroke = (layer: _indexOf(layer), erase: erase, smudge: smudge, wet: wet, cloneFrom: cloneFrom);
    _samples.clear();
  }

  @override
  void samplesPushed(Float32List values) {
    if (!muted && _stroke != null) _samples.addAll(values);
  }

  @override
  void strokeEnded({required bool cancelled}) {
    if (muted) return;
    final s = _stroke;
    _stroke = null;
    if (s != null && !cancelled && s.layer >= 0 && _samples.isNotEmpty) {
      send(
        StrokeOp(
          layer: s.layer,
          brush: _brush,
          color: _color,
          erase: s.erase,
          smudge: s.smudge,
          wet: s.wet,
          cloneFrom: s.cloneFrom,
          samples: Float32List.fromList(_samples),
        ),
      );
    }
    _samples.clear();
    onStrokeDone?.call();
  }

  @override
  void filled(Offset at, {required int layer, required int tolerance, required bool allLayers}) {
    if (!muted) send(FillOp(layer: _indexOf(layer), at: at, color: _color, tolerance: tolerance, allLayers: allLayers));
  }

  @override
  void layerAdded(int index, int id) {
    if (!muted) send(LayerOp(index));
  }

  @override
  void undone() {
    if (!muted) send(const HistoryOp(redo: false));
  }

  @override
  void redone() {
    if (!muted) send(const HistoryOp(redo: true));
  }

  /// Draws [op] from the other side onto [canvas], then puts this side's
  /// brush and colour back with [restore].
  void apply(TogetherOp op, VoidCallback restore) {
    final layers = canvas.layers;
    int layerAt(int i) => layers.isEmpty ? 0 : layers[i.clamp(0, layers.length - 1)].id;
    muted = true;
    try {
      switch (op) {
        case StrokeOp():
          canvas
            ..setBrush(op.brush)
            ..color = op.color
            ..beginStroke(
              layer: layerAt(op.layer),
              erase: op.erase,
              smudge: op.smudge,
              wet: op.wet,
              cloneFrom: op.cloneFrom,
            )
            ..pushSamples(op.samples)
            ..endStroke();
        case FillOp():
          canvas
            ..color = op.color
            ..fill(op.at, layer: layerAt(op.layer), tolerance: op.tolerance, allLayers: op.allLayers);
        case LayerOp():
          canvas.addLayer(index: op.index);
        case HistoryOp(:final redo):
          redo ? canvas.redo() : canvas.undo();
      }
      restore();
    } finally {
      muted = false;
    }
  }
}

enum TogetherState { starting, waiting, connected, stopped, failed }

/// One end of the link, host or guest: sends ops and gets the other side's.
abstract class TogetherLink {
  WebSocket? _ws;

  /// The other person's name while linked.
  final ValueNotifier<String?> partner = ValueNotifier(null);
  final ValueNotifier<TogetherState> state = ValueNotifier(TogetherState.starting);

  /// An op from the other side.
  void Function(TogetherOp op)? onOp;

  bool get linked => _ws != null;

  void send(TogetherOp op) => _ws?.add(jsonEncode(op.toJson()));

  void _listen(
    WebSocket ws, {
    void Function(Uint8List file)? onFile,
    VoidCallback? onSyncAsked,
    void Function(Map<Object?, Object?> message)? onOther,
    VoidCallback? onClosed,
  }) {
    ws.listen(
      (m) {
        if (m is List<int>) {
          if (m.length <= Together.maxMessage) onFile?.call(m is Uint8List ? m : Uint8List.fromList(m));
          return;
        }
        if (m is! String || m.length > Together.maxMessage) return;
        try {
          final j = jsonDecode(m);
          if (j is Map && j['t'] == 'sync?') {
            onSyncAsked?.call();
            return;
          }
          if (TogetherOp.fromJson(j) case final op?) {
            onOp?.call(op);
          } else if (j is Map) {
            onOther?.call(j);
          }
        } on FormatException {
          // Not ours.
        }
      },
      onDone: () {
        _lost();
        onClosed?.call();
      },
      onError: (_) => _lost(),
    );
  }

  void _lost() {
    _ws = null;
    partner.value = null;
    if (state.value != TogetherState.stopped) {
      state.value = this is TogetherHost ? TogetherState.waiting : TogetherState.stopped;
    }
  }

  Future<void> stop() async {
    state.value = TogetherState.stopped;
    final ws = _ws;
    _ws = null;
    partner.value = null;
    await ws?.close().timeout(const Duration(seconds: 1), onTimeout: () {});
  }
}

/// The side that starts: waits for one person, sends them the drawing.
class TogetherHost extends TogetherLink {
  TogetherHost({required this.drawing, String? code})
    : code = code ?? (1000 + math.Random.secure().nextInt(9000)).toString();

  /// The drawing file as it is now, to send to the one who joins.
  final Future<Uint8List?> Function() drawing;
  final String code;
  List<String> addresses = const [];
  int boundPort = 0;
  HttpServer? _server;
  RawDatagramSocket? _udp;

  Future<void> start() async {
    try {
      try {
        _server = await HttpServer.bind(InternetAddress.anyIPv4, Together.port);
      } on SocketException {
        _server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
      }
      boundPort = _server!.port;
      _server!.listen(_onRequest, onError: (_) {});
      addresses = await PadHost.localAddresses();
      try {
        _udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, Together.discoveryPort, reuseAddress: true);
        _udp!.listen((event) {
          if (event != RawSocketEvent.read) return;
          final d = _udp?.receive();
          if (d == null || utf8.decode(d.data, allowMalformed: true).trim() != Together._ask) return;
          final name = Platform.localHostname.replaceAll(RegExp(r'\s+'), ' ');
          _udp?.send(utf8.encode('${Together._answer} 1 $boundPort $name'), d.address, d.port);
        });
      } on SocketException {
        // Joiners can still type the address.
      }
      state.value = TogetherState.waiting;
    } on Object {
      state.value = TogetherState.failed;
    }
  }

  Future<void> _onRequest(HttpRequest req) async {
    if (req.uri.path != '/together' || !WebSocketTransformer.isUpgradeRequest(req)) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }
    final ws = await WebSocketTransformer.upgrade(req);
    final why = req.uri.queryParameters['code'] != code
        ? 'code'
        : _ws != null
        ? 'busy'
        : null;
    if (why != null) {
      ws.add(jsonEncode({'t': 'no', 'why': why}));
      await ws.close();
      return;
    }
    _ws = ws;
    partner.value = (req.uri.queryParameters['name'] ?? 'Guest').characters.take(40).toString();
    state.value = TogetherState.connected;
    ws.add(jsonEncode({'t': 'hello', 'name': Platform.localHostname}));
    await sendDrawing();
    _listen(ws, onSyncAsked: () => unawaited(sendDrawing()));
  }

  /// Sends the drawing as it is now, so the other side matches it.
  Future<void> sendDrawing() async {
    final ws = _ws;
    if (ws == null) return;
    final bytes = await drawing();
    if (bytes != null && identical(_ws, ws)) ws.add(bytes);
  }

  @override
  Future<void> stop() async {
    await super.stop();
    _udp?.close();
    _udp = null;
    final server = _server;
    if (server != null) {
      await Future.any<void>([server.close(force: true), Future<void>.delayed(const Duration(seconds: 1))]);
    }
    _server = null;
  }
}

/// The side that joins.
class TogetherGuest extends TogetherLink {
  TogetherGuest._(this.host);
  final PadHostInfo host;

  /// Each copy of the host's drawing, as a file: first on joining, then on
  /// each [askSync].
  void Function(Uint8List file)? onDrawing;

  /// Links to [host] with [code]. Throws [TogetherProblem] when it can't.
  static Future<TogetherGuest> join(PadHostInfo host, String code, {String name = 'Guest'}) async {
    final uri = Uri(
      scheme: 'ws',
      host: host.address,
      port: host.port,
      path: '/together',
      queryParameters: {'code': code.trim(), 'name': name},
    );
    final WebSocket ws;
    try {
      ws = await WebSocket.connect(uri.toString()).timeout(const Duration(seconds: 6));
    } on Object {
      throw TogetherProblem.unreachable;
    }
    final g = TogetherGuest._(host);
    final answer = Completer<TogetherProblem?>();
    g._listen(
      ws,
      onFile: (f) {
        final to = g.onDrawing;
        to == null ? g._early.add(f) : to(f);
      },
      onOther: (j) {
        if (answer.isCompleted) return;
        if (j['t'] == 'no') {
          answer.complete(j['why'] == 'code' ? TogetherProblem.wrongCode : TogetherProblem.busy);
        } else if (j['t'] == 'hello') {
          if (j['name'] case final String n) g.partner.value = n.characters.take(40).toString();
          answer.complete(null);
        }
      },
      onClosed: () {
        if (!answer.isCompleted) answer.complete(TogetherProblem.unreachable);
      },
    );
    g._ws = ws;
    final problem = await answer.future.timeout(
      const Duration(seconds: 6),
      onTimeout: () => TogetherProblem.unreachable,
    );
    if (problem != null) {
      g._ws = null;
      await ws.close().timeout(const Duration(seconds: 1), onTimeout: () {});
      throw problem;
    }
    g.state.value = TogetherState.connected;
    return g;
  }

  final List<Uint8List> _early = [];

  /// Files that came before [onDrawing] was set.
  List<Uint8List> takeEarlyFiles() {
    final f = List.of(_early);
    _early.clear();
    return f;
  }

  void askSync() => _ws?.add(jsonEncode({'t': 'sync?'}));

  /// Asks the network for people drawing together.
  static Future<List<PadHostInfo>> find({Duration wait = const Duration(milliseconds: 1500)}) async {
    final found = <PadHostInfo>{};
    RawDatagramSocket? s;
    try {
      s = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      s.broadcastEnabled = true;
      s.listen((event) {
        if (event != RawSocketEvent.read) return;
        final d = s?.receive();
        if (d == null) return;
        final parts = utf8.decode(d.data, allowMalformed: true).trim().split(' ');
        if (parts.length < 3 || parts[0] != Together._answer) return;
        final port = int.tryParse(parts[2]);
        if (port == null || port <= 0 || port > 65535) return;
        final name = parts.length > 3 ? parts.sublist(3).join(' ') : d.address.address;
        found.add(PadHostInfo(d.address.address, port, name.characters.take(40).toString()));
      });
      final ask = utf8.encode(Together._ask);
      for (var i = 0; i < 3; i++) {
        s.send(ask, InternetAddress('255.255.255.255'), Together.discoveryPort);
        await Future<void>.delayed(wait ~/ 3);
      }
    } on Object {
      // No broadcast here: type the address.
    } finally {
      s?.close();
    }
    return found.toList();
  }

  /// A typed address, `192.168.1.20` or `192.168.1.20:47822`.
  static PadHostInfo? parse(String text) {
    final m = RegExp(r'^([0-9.]+|[A-Za-z0-9.-]+)(?::(\d{1,5}))?$').firstMatch(text.trim());
    if (m == null) return null;
    final port = m.group(2) == null ? Together.port : int.parse(m.group(2)!);
    if (port <= 0 || port > 65535) return null;
    return PadHostInfo(m.group(1)!, port, m.group(1)!);
  }
}

enum TogetherProblem implements Exception { wrongCode, busy, unreachable }

/// Start or join drawing together.
class TogetherSheet extends StatefulWidget {
  const TogetherSheet({super.key, required this.onHost, required this.onJoin});

  /// Starts hosting and gives the host to show its code.
  final Future<TogetherHost?> Function() onHost;
  final Future<void> Function(PadHostInfo host, String code) onJoin;

  @override
  State<TogetherSheet> createState() => _TogetherSheetState();
}

class _TogetherSheetState extends State<TogetherSheet> {
  TogetherHost? _host;
  bool _joining = false, _searching = false, _busy = false;
  List<PadHostInfo> _found = const [];
  PadHostInfo? _picked;
  final _code = TextEditingController(), _address = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _code.dispose();
    _address.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() => _searching = true);
    final f = await TogetherGuest.find();
    if (!mounted) return;
    setState(() {
      _searching = false;
      _found = f;
      _picked ??= f.firstOrNull;
    });
  }

  Future<void> _join() async {
    final host = _picked ?? TogetherGuest.parse(_address.text);
    if (host == null) {
      setState(() => _problem = tr('Pick someone, or type their address.'));
      return;
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    try {
      await widget.onJoin(host, _code.text);
    } on TogetherProblem catch (p) {
      if (mounted) {
        setState(
          () => _problem = tr(switch (p) {
            TogetherProblem.wrongCode => 'That code isn\'t right. Check the code on their screen.',
            TogetherProblem.busy => 'Someone else is already drawing with them.',
            TogetherProblem.unreachable => 'Couldn\'t reach them. Check you are both on the same Wi-Fi.',
          }),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    final host = _host;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          SheetHead(tr('Draw together'), onClose: () => Navigator.pop(context)),
          Text(
            tr('Two people on one drawing, on the same Wi-Fi. No account or internet needed.'),
            style: TextStyle(fontSize: 13, color: c.text2),
          ),
          if (host != null) ...[
            Text(tr('Ask the other person to open Draw together, tap Join and type this code:')),
            Center(
              child: Text(
                host.code,
                key: const Key('together code'),
                style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, letterSpacing: 8),
              ),
            ),
            if (host.addresses.isNotEmpty)
              Text(
                tr('If they can\'t find you, they can type ${host.addresses.first}:${host.boundPort}'),
                style: TextStyle(fontSize: 12, color: c.text2),
              ),
            ValueListenableBuilder(
              valueListenable: host.partner,
              builder: (context, name, _) => Text(name == null ? tr('Waiting…') : tr('$name joined')),
            ),
          ] else if (!_joining) ...[
            StudioButton(
              'Start, and let someone join',
              onPressed: () async {
                final h = await widget.onHost();
                if (mounted && h != null) setState(() => _host = h);
              },
            ),
            TextButton(
              onPressed: () {
                setState(() => _joining = true);
                unawaited(_search());
              },
              child: Text(tr('Join someone')),
            ),
          ] else ...[
            if (_searching) const LinearProgressIndicator(),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in _found)
                  ChoiceChip(
                    label: Text('${f.name} · ${f.address}'),
                    selected: _picked == f,
                    onSelected: (_) => setState(() => _picked = f),
                  ),
              ],
            ),
            if (!_searching && _found.isEmpty)
              Text(tr('No one found yet. Type their address instead.'), style: TextStyle(color: c.text2)),
            TextField(
              controller: _address,
              decoration: InputDecoration(labelText: tr('Their address'), hintText: '192.168.1.20'),
              onChanged: (_) => setState(() => _picked = null),
            ),
            TextField(
              key: const Key('together code field'),
              controller: _code,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: InputDecoration(labelText: tr('Code')),
            ),
            if (_problem != null) Text(_problem!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            StudioButton('Join', onPressed: _busy ? null : _join),
            TextButton(onPressed: _search, child: Text(tr('Search again'))),
          ],
        ],
      ),
    );
  }
}
