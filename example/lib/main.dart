import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:gal/gal.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:stego_capture/stego_capture.dart';

void main() {
  runApp(const StegoApp());
}

const _outputOverwriteHint =
    'Рекомендуется для системных скриншотов. На Android 11+ при первом применении '
    'может открыться экран «Доступ ко всем файлам» — после разрешения перезапись '
    'будет без диалогов. На iOS тот же снимок в «Фото» (тот же asset id).';

class StegoApp extends StatelessWidget {
  const StegoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'stego_capture demo',
      themeMode: ThemeMode.light,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.teal,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
      ),
      home: const DemoPage(),
    );
  }
}

class DemoPage extends StatefulWidget {
  const DemoPage({super.key});

  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  StegoCaptureController? _controller;
  final _log = <String>[];

  StegoCaptureMode _mode = StegoCaptureMode.both;
  StegoOutputTarget _output = StegoOutputTarget.galleryOverwriteInPlace;
  bool _passThrough = true;

  @override
  void initState() {
    super.initState();
    _controller = StegoCaptureController(
      screenshot: (context, screenshotBytes) =>
          _processScreenshot(context, screenshotBytes),
      mode: _mode,
      outputTarget: _output,
      onImageSaved: (bytes) => _onSaved(bytes),
      onDiagnostic: (line) => _pushLog(line),
      onFailure: (e, st) => _pushLog('error: $e'),
    );
    unawaited(_requestPermissionsHint());
  }

  Future<Uint8List?> _processScreenshot(
    ScreenshotContext context,
    Uint8List screenshotBytes,
  ) async {
    _pushLog(
      'processScreenshot: ${screenshotBytes.length} B, '
      'programmatic=${context.isProgrammatic}',
    );
    if (!_passThrough) {
      _pushLog('skipped (pass-through off)');
      return null;
    }
    return screenshotBytes;
  }

  void _pushLog(String line) {
    final t = DateTime.now().toIso8601String().substring(11, 23);
    setState(() {
      _log.insert(0, '[$t] $line');
      if (_log.length > 30) {
        _log.removeLast();
      }
    });
  }

  void _onSaved(Uint8List bytes) {
    _pushLog('saved: ${bytes.length} bytes');
  }

  Future<void> _requestPermissionsHint() async {
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!mounted) return;
    await Gal.requestAccess(toAlbum: true);
    if (!mounted) return;
    await _ensureOverwritePermissionsIfNeeded();
  }

  void _applySettingsToController() {
    _controller!.mode = _mode;
    _controller!.outputTarget = _output;
    _pushLog('settings applied (output: ${_output.name})');
    unawaited(_ensureOverwritePermissionsIfNeeded());
  }

  Future<void> _ensureOverwritePermissionsIfNeeded() async {
    if (!Platform.isAndroid ||
        _output != StegoOutputTarget.galleryOverwriteInPlace) {
      return;
    }
    _pushLog('overwrite: requesting full storage access (one-time)…');
    final status = await Permission.manageExternalStorage.request();
    if (status.isGranted) {
      _pushLog('overwrite: storage access granted');
    } else {
      _pushLog(
        'overwrite: storage not granted ($status) — '
        'will use save+delete fallback',
      );
    }
  }

  Future<void> _runProgrammatic() async {
    _applySettingsToController();
    _pushLog('programmatic capture…');
    final result = await _controller!.captureProgrammaticScreenshot();
    if (result == null) {
      _pushLog('programmatic finished (null — see log)');
    }
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final surface = Theme.of(context).colorScheme.surface;
    return Scaffold(
      backgroundColor: surface,
      appBar: AppBar(
        title: const Text('stego_capture'),
      ),
      body: StegoCaptureWidget(
        key: ValueKey(_mode),
        controller: _controller!,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Демо: колбек получает байты скриншота и возвращает изображение '
                'для записи в галерею. Здесь — pass-through без изменений.',
                style: TextStyle(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 12),
              SwitchListTile(
                title: const Text('Pass-through (вернуть те же байты)'),
                value: _passThrough,
                onChanged: (v) => setState(() => _passThrough = v),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<StegoCaptureMode>(
                initialValue: _mode,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Screenshot source',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: StegoCaptureMode.systemListener,
                    child: Text('System screenshot'),
                  ),
                  DropdownMenuItem(
                    value: StegoCaptureMode.programmatic,
                    child: Text('Programmatic (widget)'),
                  ),
                  DropdownMenuItem(
                    value: StegoCaptureMode.both,
                    child: Text('Both'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _mode = v);
                    _controller!.mode = v;
                  }
                },
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<StegoOutputTarget>(
                initialValue: _output,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'After processing',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: StegoOutputTarget.galleryOverwriteInPlace,
                    child: Text(
                      'Изменить текущий скриншот (на месте)',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  DropdownMenuItem(
                    value: StegoOutputTarget.callback,
                    child: Text('Только callback (без записи в галерею)'),
                  ),
                  DropdownMenuItem(
                    value: StegoOutputTarget.galleryAddNew,
                    child: Text('Сохранить копию в галерею'),
                  ),
                  DropdownMenuItem(
                    value: StegoOutputTarget.galleryDeleteOldAddNew,
                    child: Text(
                      'Копия в галерею + удалить оригинал',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) {
                    setState(() => _output = v);
                    _controller!.outputTarget = v;
                  }
                },
              ),
              if (_output == StegoOutputTarget.galleryOverwriteInPlace) ...[
                const SizedBox(height: 8),
                const Text(
                  _outputOverwriteHint,
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => _applySettingsToController(),
                child: const Text('Применить настройки'),
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: (_mode == StegoCaptureMode.systemListener)
                    ? null
                    : () => unawaited(_runProgrammatic()),
                icon: const Icon(Icons.photo_camera_outlined),
                label: const Text('Capture widget'),
              ),
              const SizedBox(height: 16),
              const Text(
                'Сделайте системный скриншот — колбек получит файл из галереи '
                'и сохранит результат по выбранному режиму.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
              const SizedBox(height: 16),
              Text('Log', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              Container(
                constraints:
                    const BoxConstraints(minHeight: 120, maxHeight: 220),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.black12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: _log.isEmpty
                    ? const Text('Events appear here.')
                    : ListView.builder(
                        shrinkWrap: true,
                        itemCount: _log.length,
                        itemBuilder: (_, i) => SelectableText(_log[i]),
                      ),
              ),
              const SizedBox(height: 80),
            ],
          ),
        ),
      ),
    );
  }
}
