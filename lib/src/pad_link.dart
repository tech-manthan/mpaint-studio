import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

/// Drawing on a phone or tablet and seeing it on a computer, over the
/// local Wi-Fi. The computer is the host: it waits for one pad, shows a
/// four-digit code, and draws what the pad sends on the open drawing. The
/// pad sees a small picture of the drawing to aim by. Nothing goes beyond
/// the local network, and nothing is kept once the link closes.
///
/// Pads find hosts by asking on the network (a UDP broadcast on
/// [discoveryPort]); where a phone can't ask (iPhone and iPad need Apple's
/// permission for that), the host's address can be typed instead.
abstract final class PadLink {
  /// The host listens here when it can, or on any free port.
  static const port = 47820;
  static const discoveryPort = 47821;
  static const _ask = 'MPAINT-PAD?';
  static const _answer = 'MPAINT-PAD';
}

/// A computer found on the network.
@immutable
class PadHostInfo {
  const PadHostInfo(this.address, this.port, this.name);
  final String address;
  final int port;
  final String name;

  @override
  bool operator ==(Object other) => other is PadHostInfo && other.address == address && other.port == port;

  @override
  int get hashCode => Object.hash(address, port);
}

enum PadHostState { starting, waiting, connected, stopped, failed }

/// The computer's end: draws what a pad sends.
class PadHost {
  PadHost({
    required this.canvasSize,
    required this.onStroke,
    required this.onUndo,
    required this.onRedo,
    required this.preview,
    String? code,
  }) : code = code ?? (1000 + math.Random.secure().nextInt(9000)).toString();

  /// The drawing's size in pixels, sent to the pad for its picture's shape.
  final Size Function() canvasSize;

  /// A stroke from the pad: 0 starts, 1 continues, 2 ends it. Samples are
  /// as the engine takes them, but x and y run 0 to 1 across the drawing.
  final void Function(int phase, List<double> samples) onStroke;
  final VoidCallback onUndo, onRedo;

  /// A small PNG of the drawing as it is now, or null when unchanged.
  final Future<Uint8List?> Function() preview;

  /// The code a pad must give.
  final String code;

  final ValueNotifier<PadHostState> state = ValueNotifier(PadHostState.starting);

  /// The name the pad gave, while one is linked.
  final ValueNotifier<String?> pad = ValueNotifier(null);

  /// This computer's local network addresses, for typing on a pad.
  List<String> addresses = const [];
  int boundPort = 0;

  HttpServer? _server;
  RawDatagramSocket? _udp;
  WebSocket? _socket;
  Timer? _previewTimer;
  bool _sending = false;

  Future<void> start() async {
    try {
      try {
        _server = await HttpServer.bind(InternetAddress.anyIPv4, PadLink.port);
      } on SocketException {
        _server = await HttpServer.bind(InternetAddress.anyIPv4, 0);
      }
      boundPort = _server!.port;
      _server!.listen(_onRequest, onError: (_) {});
      addresses = await localAddresses();
      try {
        _udp = await RawDatagramSocket.bind(InternetAddress.anyIPv4, PadLink.discoveryPort, reuseAddress: true);
        _udp!.listen((event) {
          if (event != RawSocketEvent.read) return;
          final d = _udp?.receive();
          if (d == null || utf8.decode(d.data, allowMalformed: true).trim() != PadLink._ask) return;
          final name = Platform.localHostname.replaceAll(RegExp(r'\s+'), ' ');
          _udp?.send(utf8.encode('${PadLink._answer} 1 $boundPort $name'), d.address, d.port);
        });
      } on SocketException {
        // Another copy is answering, or the network won't allow it: pads
        // can still type the address.
      }
      state.value = PadHostState.waiting;
    } on Object {
      state.value = PadHostState.failed;
    }
  }

  Future<void> _onRequest(HttpRequest req) async {
    if (req.uri.path != '/pad' || !WebSocketTransformer.isUpgradeRequest(req)) {
      req.response.statusCode = HttpStatus.notFound;
      await req.response.close();
      return;
    }
    final ws = await WebSocketTransformer.upgrade(req);
    final why = req.uri.queryParameters['code'] != code
        ? 'code'
        : _socket != null
        ? 'busy'
        : null;
    if (why != null) {
      ws.add(jsonEncode({'t': 'no', 'why': why}));
      await ws.close();
      return;
    }
    _socket = ws;
    pad.value = (req.uri.queryParameters['name'] ?? 'Pad').characters.take(40).toString();
    state.value = PadHostState.connected;
    final size = canvasSize();
    ws.add(jsonEncode({'t': 'hello', 'w': size.width, 'h': size.height, 'name': Platform.localHostname}));
    _previewTimer = Timer.periodic(const Duration(milliseconds: 350), (_) => _sendPreview(force: false));
    unawaited(_sendPreview(force: true));
    ws.listen(
      (m) {
        if (m is! String || m.length > 1 << 20) return;
        try {
          final j = jsonDecode(m);
          if (j is! Map) return;
          switch (j['t']) {
            case 's':
              final ph = j['ph'], p = j['p'];
              if (ph is int && p is List && p.length % 7 == 0) {
                onStroke(ph.clamp(0, 2), [for (final v in p) v is num ? v.toDouble() : 0.0]);
              }
            case 'undo':
              onUndo();
            case 'redo':
              onRedo();
          }
        } on FormatException {
          // Ignore anything that isn't ours.
        }
      },
      onDone: _lost,
      onError: (_) => _lost(),
    );
  }

  Future<void> _sendPreview({required bool force}) async {
    final ws = _socket;
    if (ws == null || _sending) return;
    _sending = true;
    try {
      final png = await preview();
      if (png != null && _socket == ws) ws.add(png);
    } on Object {
      // A missed picture is fine; the next one follows.
    } finally {
      _sending = false;
    }
  }

  void _lost() {
    _socket = null;
    _previewTimer?.cancel();
    pad.value = null;
    if (state.value != PadHostState.stopped) state.value = PadHostState.waiting;
  }

  Future<void> stop() async {
    state.value = PadHostState.stopped;
    _previewTimer?.cancel();
    final socket = _socket;
    _socket = null;
    // A pad that has gone quiet never answers the close, so don't wait long.
    await socket?.close().timeout(const Duration(seconds: 1), onTimeout: () {});
    _udp?.close();
    _udp = null;
    final server = _server;
    if (server != null) {
      await Future.any<void>([server.close(force: true), Future<void>.delayed(const Duration(seconds: 1))]);
    }
    _server = null;
    pad.value = null;
  }

  /// IPv4 addresses on the local network, private ranges first.
  static Future<List<String>> localAddresses() async {
    try {
      final list = await NetworkInterface.list(type: InternetAddressType.IPv4);
      final all = [
        for (final i in list)
          for (final a in i.addresses)
            if (!a.isLoopback) a.address,
      ];
      bool private(String a) =>
          a.startsWith('192.168.') || a.startsWith('10.') || RegExp(r'^172\.(1[6-9]|2\d|3[01])\.').hasMatch(a);
      all.sort((a, b) => (private(a) ? 0 : 1) - (private(b) ? 0 : 1));
      return all;
    } on Object {
      return const [];
    }
  }
}

/// The pad's end: sends strokes and gets pictures of the drawing.
class PadClient {
  PadClient._(this._ws, this.host);

  final WebSocket _ws;
  final PadHostInfo host;

  /// The drawing's size, once the host has said.
  final ValueNotifier<Size?> canvasSize = ValueNotifier(null);

  /// The newest picture of the drawing (PNG).
  final ValueNotifier<Uint8List?> picture = ValueNotifier(null);
  final ValueNotifier<bool> open = ValueNotifier(true);

  /// Links to [host] with [code]. Throws a [PadLinkError] when it can't.
  static Future<PadClient> connect(PadHostInfo host, String code, {String name = 'Pad'}) async {
    final uri = Uri(
      scheme: 'ws',
      host: host.address,
      port: host.port,
      path: '/pad',
      queryParameters: {'code': code.trim(), 'name': name},
    );
    final WebSocket ws;
    try {
      ws = await WebSocket.connect(uri.toString()).timeout(const Duration(seconds: 6));
    } on Object {
      throw const PadLinkError(PadLinkProblem.unreachable);
    }
    final c = PadClient._(ws, host);
    final answer = Completer<PadLinkProblem?>();
    ws.listen(
      (m) {
        if (m is String && m.contains('"t":"no"')) {
          if (!answer.isCompleted) {
            answer.complete(m.contains('code') ? PadLinkProblem.wrongCode : PadLinkProblem.busy);
          }
          return;
        }
        if (m is String && m.contains('"t":"hello"') && !answer.isCompleted) answer.complete(null);
        if (m is List<int>) {
          c.picture.value = m is Uint8List ? m : Uint8List.fromList(m);
          return;
        }
        if (m is! String) return;
        try {
          final j = jsonDecode(m);
          if (j is Map && j['t'] == 'hello') {
            final w = j['w'], h = j['h'];
            if (w is num && h is num && w > 0 && h > 0) c.canvasSize.value = Size(w.toDouble(), h.toDouble());
          }
        } on FormatException {
          // Not ours.
        }
      },
      onDone: () {
        c.open.value = false;
        if (!answer.isCompleted) answer.complete(PadLinkProblem.unreachable);
      },
      onError: (_) => c.open.value = false,
    );
    final problem = await answer.future.timeout(
      const Duration(seconds: 6),
      onTimeout: () => PadLinkProblem.unreachable,
    );
    if (problem != null) {
      await ws.close();
      throw PadLinkError(problem);
    }
    return c;
  }

  /// Sends part of a stroke: [phase] 0 starts, 1 continues, 2 ends.
  void stroke(int phase, List<double> samples) {
    if (!open.value) return;
    _ws.add(
      jsonEncode({
        't': 's',
        'ph': phase,
        'p': [for (final v in samples) _round(v)],
      }),
    );
  }

  static num _round(double v) => v.isFinite ? (v * 100000).round() / 100000 : 0;

  void undo() => open.value ? _ws.add(jsonEncode({'t': 'undo'})) : null;
  void redo() => open.value ? _ws.add(jsonEncode({'t': 'redo'})) : null;

  Future<void> close() async {
    open.value = false;
    await _ws.close().timeout(const Duration(seconds: 1), onTimeout: () {});
  }

  /// Asks the network for hosts and returns those that answer within
  /// [wait].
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
        if (parts.length < 3 || parts[0] != PadLink._answer) return;
        final port = int.tryParse(parts[2]);
        if (port == null || port <= 0 || port > 65535) return;
        final name = parts.length > 3 ? parts.sublist(3).join(' ') : d.address.address;
        found.add(PadHostInfo(d.address.address, port, name.characters.take(40).toString()));
      });
      final ask = utf8.encode(PadLink._ask);
      for (var i = 0; i < 3; i++) {
        s.send(ask, InternetAddress('255.255.255.255'), PadLink.discoveryPort);
        await Future<void>.delayed(wait ~/ 3);
      }
    } on Object {
      // No broadcast here (iPhone, iPad, some networks): type the address.
    } finally {
      s?.close();
    }
    return found.toList();
  }

  /// A host from a typed address: `192.168.1.20` or `192.168.1.20:47820`.
  static PadHostInfo? parse(String text) {
    final t = text.trim();
    final m = RegExp(r'^([0-9.]+|[A-Za-z0-9.-]+)(?::(\d{1,5}))?$').firstMatch(t);
    if (m == null) return null;
    final port = m.group(2) == null ? PadLink.port : int.parse(m.group(2)!);
    if (port <= 0 || port > 65535) return null;
    return PadHostInfo(m.group(1)!, port, m.group(1)!);
  }
}

enum PadLinkProblem { wrongCode, busy, unreachable }

class PadLinkError implements Exception {
  const PadLinkError(this.problem);
  final PadLinkProblem problem;
}
