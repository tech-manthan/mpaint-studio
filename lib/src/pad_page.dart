import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mpaint/mpaint.dart';

import 'l10n.dart';
import 'pad_link.dart';
import 'theme.dart';
import 'ui.dart';

/// Use this phone or tablet as a drawing pad for MPaint Studio on a
/// computer: find the computer, give its code, then draw.
class PadConnectPage extends StatefulWidget {
  const PadConnectPage({super.key, this.search = PadClient.find, this.connect = PadClient.connect});

  final Future<List<PadHostInfo>> Function() search;
  final Future<PadClient> Function(PadHostInfo host, String code, {String name}) connect;

  @override
  State<PadConnectPage> createState() => _PadConnectPageState();
}

class _PadConnectPageState extends State<PadConnectPage> {
  List<PadHostInfo> _found = const [];
  bool _searching = false, _connecting = false;
  PadHostInfo? _picked;
  final _address = TextEditingController();
  final _code = TextEditingController();
  String? _problem;

  @override
  void initState() {
    super.initState();
    unawaited(_search());
  }

  @override
  void dispose() {
    _address.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() => _searching = true);
    final found = await widget.search();
    if (!mounted) return;
    setState(() {
      _found = found;
      _searching = false;
      _picked ??= found.length == 1 ? found.first : null;
    });
  }

  Future<void> _connect() async {
    final host = _picked ?? PadClient.parse(_address.text);
    if (host == null) {
      setState(() => _problem = tr('Pick a computer, or type its address.'));
      return;
    }
    if (!RegExp(r'^\d{4}$').hasMatch(_code.text.trim())) {
      setState(() => _problem = tr('Type the four-digit code the computer shows.'));
      return;
    }
    setState(() {
      _connecting = true;
      _problem = null;
    });
    try {
      final client = await widget.connect(host, _code.text.trim(), name: Platform.localHostname);
      if (!mounted) {
        unawaited(client.close());
        return;
      }
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PadView(client: client)));
      unawaited(client.close());
    } on PadLinkError catch (e) {
      setState(
        () => _problem = switch (e.problem) {
          PadLinkProblem.wrongCode => tr('That code isn\'t right. Check the code on the computer.'),
          PadLinkProblem.busy => tr('Another pad is linked to that computer. Unlink it there first.'),
          PadLinkProblem.unreachable => tr(
            'Couldn\'t reach that computer. Check both are on the same Wi-Fi and the computer is waiting for a pad.',
          ),
        },
      );
    } finally {
      if (mounted) setState(() => _connecting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(tr('Use as a drawing pad'))),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            tr(
              'Draw here and see it on MPaint Studio on your computer. On the computer, choose Phone as a drawing pad, then pick it below and type the code it shows. Both need to be on the same Wi-Fi.',
            ),
            style: TextStyle(fontSize: 14, color: c.text2),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(child: SectionLabel(tr('Computers found'))),
              if (_searching)
                const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              else
                TextButton(onPressed: _search, child: Text(tr('Search again'))),
            ],
          ),
          if (_found.isEmpty && !_searching)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                tr('None found yet. You can type the address the computer shows instead.'),
                style: TextStyle(fontSize: 13, color: c.text2),
              ),
            ),
          for (final h in _found)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(_picked == h ? Icons.radio_button_checked : Icons.radio_button_off, color: c.accent),
              title: Text(h.name),
              subtitle: Text(h.address),
              onTap: () => setState(() => _picked = _picked == h ? null : h),
            ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('pad address'),
            controller: _address,
            enabled: _picked == null,
            keyboardType: TextInputType.url,
            decoration: InputDecoration(labelText: tr('Or the computer\'s address'), hintText: '192.168.1.20'),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('pad code'),
            controller: _code,
            keyboardType: TextInputType.number,
            maxLength: 4,
            decoration: InputDecoration(labelText: tr('Code')),
          ),
          if (_problem != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_problem!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          StudioButton(_connecting ? 'Linking…' : 'Link and draw', onPressed: _connecting ? null : _connect),
        ],
      ),
    );
  }
}

/// The pad itself: a picture of the drawing to aim by, and every touch or
/// pen stroke on it sent to the computer.
class PadView extends StatefulWidget {
  const PadView({super.key, required this.client});
  final PadClient client;

  @override
  State<PadView> createState() => _PadViewState();
}

class _PadViewState extends State<PadView> {
  final _writer = SampleWriter();
  final List<double> _pending = [];
  int? _pointer;
  int _phase = 0;
  Rect _area = Rect.zero;
  bool _scheduled = false;

  PadClient get _c => widget.client;

  @override
  void initState() {
    super.initState();
    _c.open.addListener(_onOpen);
  }

  @override
  void dispose() {
    _c.open.removeListener(_onOpen);
    super.dispose();
  }

  void _onOpen() {
    if (!_c.open.value && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('The computer closed the link'))));
      Navigator.of(context).maybePop();
    }
  }

  ViewTransform get _toUnit => ViewTransform(
    1 / _area.width.clamp(1, double.infinity),
    0,
    0,
    1 / _area.height.clamp(1, double.infinity),
    -_area.left / _area.width.clamp(1, double.infinity),
    -_area.top / _area.height.clamp(1, double.infinity),
  );

  void _add(PointerEvent e) {
    final buf = List<double>.filled(sampleStride, 0);
    _writer.write(e, 1, _toUnit, buf, 0);
    _pending.addAll(buf);
  }

  void _flushSoon() {
    if (_scheduled) return;
    _scheduled = true;
    SchedulerBinding.instance.scheduleFrameCallback((_) {
      _scheduled = false;
      _flush();
    });
    SchedulerBinding.instance.scheduleFrame();
  }

  void _flush() {
    if (_pending.isEmpty) return;
    _c.stroke(_phase, List.of(_pending));
    _pending.clear();
    if (_phase == 0) _phase = 1;
  }

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return Scaffold(
      backgroundColor: c.desk,
      appBar: AppBar(
        title: Text(tr('Drawing on ${_c.host.name}')),
        actions: [
          IconButton(tooltip: tr('Undo'), icon: const Icon(Icons.undo), onPressed: _c.undo),
          IconButton(tooltip: tr('Redo'), icon: const Icon(Icons.redo), onPressed: _c.redo),
        ],
      ),
      body: ValueListenableBuilder<Size?>(
        valueListenable: _c.canvasSize,
        builder: (context, size, _) => LayoutBuilder(
          builder: (context, box) {
            final s = size ?? const Size(4, 3);
            final scale = (box.maxWidth - 24) / s.width < (box.maxHeight - 24) / s.height
                ? (box.maxWidth - 24) / s.width
                : (box.maxHeight - 24) / s.height;
            final w = s.width * scale, h = s.height * scale;
            _area = Rect.fromLTWH((box.maxWidth - w) / 2, (box.maxHeight - h) / 2, w, h);
            return Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) {
                if (_pointer != null) return;
                _pointer = e.pointer;
                _phase = 0;
                _writer.begin(e);
                _add(e);
                _flush();
              },
              onPointerMove: (e) {
                if (e.pointer != _pointer) return;
                _add(e);
                _flushSoon();
              },
              onPointerUp: (e) {
                if (e.pointer != _pointer) return;
                _add(e);
                _phase = _phase == 0 ? 0 : 1;
                _flush();
                _c.stroke(2, const []);
                _pointer = null;
              },
              onPointerCancel: (e) {
                if (e.pointer != _pointer) return;
                _flush();
                _c.stroke(2, const []);
                _pointer = null;
              },
              child: Stack(
                children: [
                  Positioned.fromRect(
                    rect: _area,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFFFF),
                        boxShadow: [BoxShadow(color: c.line, blurRadius: 6)],
                      ),
                      child: ValueListenableBuilder<Uint8List?>(
                        valueListenable: _c.picture,
                        builder: (context, png, _) => png == null
                            ? Center(child: Text(tr('Waiting for the drawing…')))
                            : Image.memory(png, fit: BoxFit.fill, gaplessPlayback: true),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// The computer's side: the code and address to give the pad, and whether
/// one is linked.
class PadHostSheet extends StatelessWidget {
  const PadHostSheet({super.key, required this.host, required this.onStop, this.onClose});
  final PadHost host;
  final VoidCallback onStop;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final c = StudioColors.of(context);
    return ValueListenableBuilder<PadHostState>(
      valueListenable: host.state,
      builder: (context, state, _) => ValueListenableBuilder<String?>(
        valueListenable: host.pad,
        builder: (context, pad, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SheetHead(tr('Phone as a drawing pad'), onClose: onClose),
            if (state == PadHostState.failed)
              Text(
                tr('This computer couldn\'t wait for a pad. Another app may be using the network port.'),
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              )
            else ...[
              Text(
                tr(
                  'On your phone or tablet, open MPaint Studio, choose More, then Use as a drawing pad, and type this code:',
                ),
                style: TextStyle(fontSize: 14, color: c.text2),
              ),
              const SizedBox(height: 10),
              Center(
                child: Text(
                  host.code,
                  key: const Key('pad code shown'),
                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, letterSpacing: 8),
                ),
              ),
              if (host.addresses.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  tr('If the phone doesn\'t find this computer, type this address:'),
                  style: TextStyle(fontSize: 13, color: c.text2),
                ),
                SelectableText(
                  host.boundPort == PadLink.port ? host.addresses.first : '${host.addresses.first}:${host.boundPort}',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                spacing: 8,
                children: [
                  Icon(
                    pad != null ? Icons.check_circle : Icons.hourglass_empty,
                    color: pad != null ? c.accent : c.text2,
                    size: 20,
                  ),
                  Expanded(
                    child: Text(
                      pad != null ? tr('$pad is linked. Draw on it.') : tr('Waiting for a pad on the same Wi-Fi…'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                tr('Strokes from the pad use the brush and colour chosen here, on the selected layer.'),
                style: TextStyle(fontSize: 12, color: c.text2),
              ),
            ],
            const SizedBox(height: 12),
            StudioButton('Stop', kind: StudioButtonKind.soft, onPressed: onStop),
          ],
        ),
      ),
    );
  }
}
