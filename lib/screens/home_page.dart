import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:archive/archive.dart';
import 'package:intl/intl.dart';
import '../models/scan_settings.dart';
import '../models/crop_corners.dart';
import '../models/history_snapshot.dart';
import '../models/scan_page.dart';
import '../models/preset.dart';
import '../models/view_mode.dart';
import '../services/image_processor.dart';
import '../theme/app_colors.dart';
import '../widgets/tool_chip.dart';
import '../widgets/action_button.dart';
import '../widgets/image_display.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final ImagePicker _picker = ImagePicker();
  final List<ScanPage> _pages = [];
  int _activeIndex = 0;
  ViewMode _viewMode = ViewMode.scanned;
  bool _cropMode = false;
  CropCorners? _cropCorners;
  final List<HistorySnapshot> _history = [];
  int _historyPointer = -1;
  static const int _historyLimit = 30;
  String? _toastMessage;
  bool _processing = false;

  String? _draggingCorner;
  double _comparePosition = 0.5;

  ScanPage? get _activePage => _pages.isNotEmpty ? _pages[_activeIndex] : null;

  @override
  void initState() {
    super.initState();
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  void _showToast(String msg, {Color? color}) {
    setState(() => _toastMessage = msg);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted && _toastMessage == msg) {
        setState(() => _toastMessage = null);
      }
    });
  }

  void _pushHistory() {
    final p = _activePage;
    if (p == null) return;
    _history.length = _historyPointer + 1;
    _history.add(HistorySnapshot(
      settings: p.settings.copy(),
      colorMode: p.settings.colorMode,
      rotation: p.rotation,
      cropCorners: _cropCorners?.copy(),
      processedBytes: p.processedBytes,
    ));
    if (_history.length > _historyLimit) _history.removeAt(0);
    _historyPointer = _history.length - 1;
  }

  void _undo() {
    if (_historyPointer <= 0) return;
    _historyPointer--;
    final snap = _history[_historyPointer];
    final p = _activePage;
    if (p == null) return;
    p.settings = snap.settings.copy();
    p.settings.colorMode = snap.colorMode;
    p.rotation = snap.rotation;
    _cropCorners = snap.cropCorners?.copy();
    p.processedBytes = snap.processedBytes;
    setState(() {});
    _showToast('Undo');
  }

  Future<void> _processActivePage() async {
    final p = _activePage;
    if (p == null || p.originalImage == null) return;
    setState(() => _processing = true);
    await Future.delayed(const Duration(milliseconds: 10));
    try {
      p.processedBytes =
          ImageProcessor.process(p.originalImage!, p.settings, p.rotation);
    } catch (_) {}
    if (mounted) setState(() => _processing = false);
  }

  void _triggerReprocess() {
    _pushHistory();
    _processActivePage();
  }

  Future<void> _pickImages() async {
    try {
      final files = await _picker.pickMultiImage();
      if (files.isEmpty) return;
      setState(() => _processing = true);
      for (final f in files) {
        final bytes = await f.readAsBytes();
        final image = img.decodeImage(bytes);
        if (image == null) continue;
        final page = ScanPage(image, bytes, f.name);
        _pages.add(page);
        _activeIndex = _pages.length - 1;
        _cropCorners = null;
        _viewMode = ViewMode.scanned;
        if (_cropMode) _cropMode = false;
        _history.clear();
        _historyPointer = -1;
        await _processActivePage();
        _pushHistory();
      }
      if (mounted) {
        setState(() => _processing = false);
        _showToast('${files.length} image(s) loaded');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _processing = false);
        _showToast('Error loading images');
      }
    }
  }

  Future<void> _pickCamera() async {
    try {
      final file = await _picker.pickImage(source: ImageSource.camera);
      if (file == null) return;
      setState(() => _processing = true);
      final bytes = await file.readAsBytes();
      final image = img.decodeImage(bytes);
      if (image == null) {
        if (mounted) setState(() => _processing = false);
        return;
      }
      final page = ScanPage(image, bytes, file.name);
      _pages.add(page);
      _activeIndex = _pages.length - 1;
      _cropCorners = null;
      _viewMode = ViewMode.scanned;
      _cropMode = false;
      _history.clear();
      _historyPointer = -1;
      await _processActivePage();
      _pushHistory();
      if (mounted) {
        setState(() => _processing = false);
        _showToast('Photo captured');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _processing = false);
        _showToast('Camera error');
      }
    }
  }

  void _deletePage(int index) {
    if (_pages.isEmpty) return;
    if (_pages.length == 1) {
      _resetEverything();
      return;
    }
    final wasActive = index == _activeIndex;
    _pages.removeAt(index);
    if (wasActive) {
      _activeIndex =
          _activeIndex >= _pages.length ? _pages.length - 1 : _activeIndex;
    } else if (index < _activeIndex) {
      _activeIndex--;
    }
    _cropCorners = null;
    _cropMode = false;
    _viewMode = ViewMode.scanned;
    _history.clear();
    _historyPointer = -1;
    setState(() {});
    _showToast('Page deleted');
  }

  void _resetEverything() {
    _pages.clear();
    _activeIndex = 0;
    _cropCorners = null;
    _cropMode = false;
    _viewMode = ViewMode.scanned;
    _history.clear();
    _historyPointer = -1;
    _comparePosition = 0.5;
    setState(() {});
  }

  void _enterCropMode() {
    if (_activePage == null) return;
    _cropMode = true;
    _viewMode = ViewMode.crop;
    if (_cropCorners == null) _cropCorners = CropCorners();
    setState(() {});
    _showToast('Drag corners, then tap Apply Crop');
  }

  void _exitCropMode() {
    _cropMode = false;
    _viewMode = ViewMode.scanned;
    setState(() {});
  }

  Future<void> _applyCrop() async {
    if (!_cropMode || _cropCorners == null || _activePage == null) return;
    final p = _activePage!;
    if (p.originalImage == null) return;
    _pushHistory();
    setState(() => _processing = true);
    final newBytes = await Future(
      () => ImageProcessor.applyCrop(p.originalImage!, _cropCorners!, p.rotation),
    );
    if (newBytes == null) {
      if (mounted) setState(() => _processing = false);
      _showToast('Crop area too small');
      return;
    }
    final newImg = img.decodeImage(newBytes);
    if (newImg == null) {
      if (mounted) setState(() => _processing = false);
      return;
    }
    p.originalImage = newImg;
    p.originalBytes = newBytes;
    p.processedBytes = null;
    p.rotation = 0;
    _cropCorners = null;
    _exitCropMode();
    await _processActivePage();
    _pushHistory();
    if (mounted) {
      setState(() => _processing = false);
      _showToast('Crop applied', color: Colors.green);
    }
  }

  Future<void> _autoCrop() async {
    final p = _activePage;
    if (p?.originalImage == null) {
      _showToast('No image');
      return;
    }
    setState(() => _processing = true);
    final corners =
        await Future(() => ImageProcessor.autoCrop(p!.originalImage!));
    if (corners == null) {
      if (mounted) setState(() => _processing = false);
      _showToast('Could not detect document');
      return;
    }
    _cropCorners = corners;
    if (!_cropMode) _enterCropMode();
    if (mounted) {
      setState(() => _processing = false);
      _showToast('Auto crop detected', color: Colors.green);
    }
  }

  Future<void> _aiEnhance() async {
    final p = _activePage;
    if (p?.originalImage == null) {
      _showToast('No image');
      return;
    }
    _pushHistory();
    setState(() => _processing = true);
    final enhanced =
        await Future(() => ImageProcessor.aiEnhance(p!.originalImage!));
    if (enhanced == null) {
      if (mounted) setState(() => _processing = false);
      _showToast('AI enhance failed');
      return;
    }
    final newImg = img.decodeImage(enhanced);
    if (newImg == null) {
      if (mounted) setState(() => _processing = false);
      return;
    }
    p.originalImage = newImg;
    p.originalBytes = enhanced;
    p.processedBytes = null;
    p.settings = ScanSettings();
    p.settings.colorMode = false;
    await _processActivePage();
    _pushHistory();
    if (mounted) {
      setState(() => _processing = false);
      _showToast('AI text enhancement complete', color: Colors.green);
    }
  }

  void _autoAnalyze() {
    final p = _activePage;
    if (p?.originalImage == null) {
      _showToast('No image');
      return;
    }
    _pushHistory();
    final newSettings = ImageProcessor.autoAnalyze(p!.originalImage!);
    p.settings = newSettings;
    _triggerReprocess();
    _showToast('Auto-adjusted', color: Colors.green);
  }

  void _applyToAll() {
    if (_pages.length < 2) {
      _showToast('Need at least 2 pages');
      return;
    }
    final current = _activePage;
    if (current == null) return;
    final targetSettings = current.settings.copy();
    final targetColor = current.settings.colorMode;
    setState(() => _processing = true);
    Future(() async {
      for (int i = 0; i < _pages.length; i++) {
        if (i == _activeIndex) continue;
        final p = _pages[i];
        p.settings = targetSettings.copy();
        p.settings.colorMode = targetColor;
        if (p.originalImage != null) {
          p.processedBytes =
              ImageProcessor.process(p.originalImage!, p.settings, p.rotation);
        }
      }
      if (mounted) {
        setState(() => _processing = false);
        _showToast('Applied to all pages', color: Colors.green);
      }
    });
  }

  void _rotate() {
    final p = _activePage;
    if (p == null) return;
    _pushHistory();
    p.rotation = (p.rotation + 90) % 360;
    _triggerReprocess();
  }

  void _applyPreset(Preset preset) {
    final p = _activePage;
    if (p == null) return;
    _pushHistory();
    p.settings.threshold = preset.threshold;
    p.settings.contrast = preset.contrast;
    p.settings.brightness = preset.brightness;
    p.settings.shadow = preset.shadow;
    p.settings.sharpen = preset.sharpen;
    p.settings.saturation = preset.saturation;
    p.settings.colorMode = preset.colorMode;
    _triggerReprocess();
    _showToast(preset.label);
  }

  Future<void> _downloadJpg() async {
    final p = _activePage;
    if (p == null) {
      _showToast('Nothing to download');
      return;
    }
    try {
      final bytes = p.processedBytes ?? p.originalBytes;
      if (bytes.isEmpty) {
        _showToast('Nothing to download');
        return;
      }
      final dir = await getTemporaryDirectory();
      final name = p.fileName.isNotEmpty
          ? p.fileName
          : 'scan_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final file = File('${dir.path}/$name');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)], text: 'Came-Scanner Scan');
      _showToast('Downloaded: $name', color: Colors.green);
    } catch (e) {
      _showToast('Error saving file');
    }
  }

  Future<void> _exportPdf() async {
    if (_pages.every((p) => p.processedBytes == null && p.originalBytes.isEmpty)) {
      _showToast('No scans');
      return;
    }
    setState(() => _processing = true);
    try {
      final pdf = pw.Document();
      for (final page in _pages) {
        final bytes = page.processedBytes ?? page.originalBytes;
        if (bytes.isEmpty) continue;
        try {
          final image = pw.MemoryImage(bytes);
          final pageFormat = PdfPageFormat.a4;
          pdf.addPage(
            pw.Page(
              pageFormat: pageFormat,
              margin: const pw.EdgeInsets.all(20),
              build: (ctx) {
                final mw = pageFormat.availableWidth;
                final mh = pageFormat.availableHeight;
                final aspect = image.width! / image.height!;
                double dw, dh;
                if (aspect > mw / mh) {
                  dw = mw;
                  dh = mw / aspect;
                } else {
                  dh = mh;
                  dw = mh * aspect;
                }
                return pw.Center(
                    child: pw.Image(image, width: dw, height: dh));
              },
            ),
          );
        } catch (_) {}
      }
      final dir = await getTemporaryDirectory();
      final name =
          'scan_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.pdf';
      final file = File('${dir.path}/$name');
      await file.writeAsBytes(await pdf.save());
      await Share.shareXFiles([XFile(file.path)], text: 'Came-Scanner PDF');
      _showToast('PDF exported', color: Colors.green);
    } catch (e) {
      _showToast('PDF export error');
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  Future<void> _exportZip() async {
    if (_pages.every((p) => p.processedBytes == null && p.originalBytes.isEmpty)) {
      _showToast('No scans to download');
      return;
    }
    setState(() => _processing = true);
    try {
      final archive = Archive();
      final usedNames = <String>{};

      String getUniqueName(String name) {
        if (!usedNames.contains(name)) {
          usedNames.add(name);
          return name;
        }
        final dotIdx = name.lastIndexOf('.');
        final base = dotIdx > 0 ? name.substring(0, dotIdx) : name;
        final ext = dotIdx > 0 ? name.substring(dotIdx) : '.jpg';
        int counter = 2;
        String newName;
        do {
          newName = '${base}_$counter$ext';
          counter++;
        } while (usedNames.contains(newName));
        usedNames.add(newName);
        return newName;
      }

      for (int i = 0; i < _pages.length; i++) {
        final p = _pages[i];
        final bytes = p.processedBytes ?? p.originalBytes;
        if (bytes.isEmpty) continue;
        final originalName =
            p.fileName.isNotEmpty ? p.fileName : 'scan_${i + 1}.jpg';
        final uniqueName = getUniqueName(originalName);
        archive.addFile(
            ArchiveFile(uniqueName, bytes.length, bytes.toList()));
      }

      final encoded = ZipEncoder().encode(archive);
      if (encoded == null) throw Exception('ZIP encode failed');
      final dir = await getTemporaryDirectory();
      final name =
          'scans_all_${DateFormat('yyyyMMdd_HHmmss').format(DateTime.now())}.zip';
      final file = File('${dir.path}/$name');
      await file.writeAsBytes(encoded);
      await Share.shareXFiles([XFile(file.path)], text: 'Came-Scanner ZIP');
      _showToast('ZIP downloaded (${_pages.length} pages)', color: Colors.green);
    } catch (e) {
      _showToast('ZIP creation error');
    } finally {
      if (mounted) setState(() => _processing = false);
    }
  }

  String _sliderLabel(double val, {bool signed = false}) {
    if (signed) return '${val >= 0 ? '+' : ''}${val.round()}%';
    return '${val.round()}%';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).extension<AppColors>()!;
    final p = _activePage;
    final canUndo = _historyPointer > 0;

    return Scaffold(
      backgroundColor: colors.bgDeep,
      body: Stack(
        children: [
          SingleChildScrollView(
            child: Column(
              children: [
                const SizedBox(height: 40),
                _buildHeader(colors),
                const SizedBox(height: 16),
                if (_pages.isEmpty)
                  _buildUploadCard(colors)
                else
                  _buildPreviewCard(colors, p!),
                _buildFooter(colors),
                const SizedBox(height: 60),
              ],
            ),
          ),
          if (_toastMessage != null)
            Positioned(
              bottom: 80,
              left: 0,
              right: 0,
              child: _buildToast(colors),
            ),
          if (_processing)
            Container(
              color: Colors.black38,
              child: const Center(child: CircularProgressIndicator()),
            ),
        ],
      ),
    );
  }

  Widget _buildHeader(AppColors colors) {
    return GestureDetector(
      onTap: () {},
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFBBF24), Color(0xFFF59E0B)],
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFBBF24).withOpacity(0.35),
                  blurRadius: 24,
                ),
              ],
            ),
            child: const Center(
              child: Text('\u26A1', style: TextStyle(fontSize: 28)),
            ),
          ),
          const SizedBox(height: 8),
          ShaderMask(
            shaderCallback: (bounds) => const LinearGradient(
              colors: [Color(0xFFFBBF24), Color(0xFFF59E0B)],
            ).createShader(bounds),
            child: const Text(
              'Came-Scanner',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Powered by Ali-Tools \u2726',
            style: TextStyle(
              fontSize: 12,
              color: colors.textMuted,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUploadCard(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        children: [
          GestureDetector(
            onTap: _pickImages,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 42, horizontal: 18),
              decoration: BoxDecoration(
                color: const Color(0xFF141A24),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: colors.border, width: 2.5),
              ),
              child: Column(
                children: [
                  const Text('\uD83D\uDCF7',
                      style: TextStyle(fontSize: 58)),
                  const SizedBox(height: 8),
                  Text(
                    'Tap or drop a photo here',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'JPG \u00B7 PNG \u00B7 WEBP \u00B7 HEIC',
                    style: TextStyle(
                      fontSize: 12,
                      color: colors.textMuted,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _actionBtn(
                    '\uD83D\uDCC4 Select Single File', () => _pickImages(),
                    colors),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _actionBtn('\uD83D\uDCC1 Camera', _pickCamera, colors),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _actionBtn(
      String text, VoidCallback onTap, AppColors colors) {
    return Material(
      color: colors.bgSurface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: colors.border),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: colors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPreviewCard(AppColors colors, ScanPage p) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          color: colors.bgCard,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: colors.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.4),
              blurRadius: 12,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 4),
              child: Text(
                'VIEW & TOOLS',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: colors.textMuted,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            _buildToolbar(colors),
            const SizedBox(height: 8),
            ImageDisplay(
              page: p,
              viewMode: _viewMode,
              cropMode: _cropMode,
              cropCorners: _cropCorners,
              processing: _processing,
              comparePosition: _comparePosition,
              onCompareUpdate: (v) => setState(() => _comparePosition = v),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                'FILTERS',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: colors.textMuted,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            _buildPresets(colors),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                'ADJUST',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: colors.textMuted,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            _buildSliders(colors),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18),
              child: Text(
                'ACTIONS',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  color: colors.textMuted,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            _buildActionButtons(colors, canUndo),
            const SizedBox(height: 12),
            _buildPageStrip(colors),
            _buildInfoBar(colors, p),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildToolbar(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          toolChip('\u2728 Scanned',
              _viewMode == ViewMode.scanned && !_cropMode, () {
            if (_cropMode) _exitCropMode();
            setState(() => _viewMode = ViewMode.scanned);
          }, colors),
          toolChip('\uD83D\uDCF1 Original',
              _viewMode == ViewMode.original, () {
            if (_cropMode) _exitCropMode();
            setState(() => _viewMode = ViewMode.original);
          }, colors),
          toolChip('\uD83D\uDD0D Compare',
              _viewMode == ViewMode.compare, () {
            if (_cropMode) _exitCropMode();
            setState(() => _viewMode = ViewMode.compare);
          }, colors),
          toolChip('\u2702\uFE0F Crop', _cropMode, () {
            if (_cropMode) {
              _exitCropMode();
            } else {
              _enterCropMode();
            }
          }, colors),
          const SizedBox(
            width: 4,
            child: VerticalDivider(width: 1, color: colors.border),
          ),
          toolChip('\uD83E\uDE84 Auto Crop', false, _autoCrop, colors,
              small: true),
          toolChip('\uD83E\uDD16 AI Enhance', false, _aiEnhance, colors,
              ai: true, small: true),
          toolChip('\uD83D\uDD27 Auto', false, _autoAnalyze, colors,
              accent: true, small: true),
          if (_cropMode)
            toolChip('\u2705 Apply Crop', false, _applyCrop, colors,
                green: true, small: true),
        ],
      ),
    );
  }

  Widget _buildPresets(AppColors colors) {
    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        children: [
          Center(
            child: Text(
              'Presets:',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: colors.textMuted,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(width: 4),
          ...presets.map((preset) {
            final isActive =
                _activePage != null && _isPresetActive(preset);
            return Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Material(
                color: isActive ? colors.accent : colors.bgSurface,
                borderRadius: BorderRadius.circular(16),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _applyPreset(preset),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 11, vertical: 5),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: isActive ? colors.accent : colors.border,
                      ),
                    ),
                    child: Text(
                      preset.label,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: isActive
                            ? Colors.white
                            : colors.textSecondary,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  bool _isPresetActive(Preset preset) {
    final s = _activePage!.settings;
    return (s.threshold - preset.threshold).abs() < 5 &&
        (s.contrast - preset.contrast).abs() < 5 &&
        (s.brightness - preset.brightness).abs() < 5 &&
        (s.shadow - preset.shadow).abs() < 5 &&
        (s.sharpen - preset.sharpen).abs() < 5 &&
        (s.saturation - preset.saturation).abs() < 10 &&
        s.colorMode == preset.colorMode;
  }

  Widget _buildSliders(AppColors colors) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Column(
        children: [
          _sliderRow(
            '\uD83D\uDD06 Whitening',
            _activePage?.settings.threshold ?? 60,
            15, 95,
            (v) {
              if (_activePage == null) return;
              _activePage!.settings.threshold = v;
              _onSliderChange();
            },
            colors,
          ),
          _sliderRow(
            '\uD83C\uDF13 Contrast',
            _activePage?.settings.contrast ?? 28,
            0, 65,
            (v) {
              if (_activePage == null) return;
              _activePage!.settings.contrast = v;
              _onSliderChange();
            },
            colors,
          ),
          _sliderRow(
            '\uD83D\uDCA1 Brightness',
            _activePage?.settings.brightness ?? 8,
            -25, 45,
            (v) {
              if (_activePage == null) return;
              _activePage!.settings.brightness = v;
              _onSliderChange();
            },
            colors,
            signed: true,
          ),
          _sliderRow(
            '\uD83C\uDF11 Shadow Lift',
            _activePage?.settings.shadow ?? 20,
            0, 100,
            (v) {
              if (_activePage == null) return;
              _activePage!.settings.shadow = v;
              _onSliderChange();
            },
            colors,
          ),
          _sliderRow(
            '\u2728 Sharpness',
            _activePage?.settings.sharpen ?? 35,
            0, 80,
            (v) {
              if (_activePage == null) return;
              _activePage!.settings.sharpen = v;
              _onSliderChange();
            },
            colors,
          ),
          _sliderRow(
            '\uD83C\uDF9A\uFE0F Saturation',
            _activePage?.settings.saturation ?? 10,
            -50, 50,
            (v) {
              if (_activePage == null) return;
              _activePage!.settings.saturation = v;
              _onSliderChange();
            },
            colors,
            signed: true,
          ),
        ],
      ),
    );
  }

  Widget _sliderRow(
    String label,
    double value,
    double min,
    double max,
    ValueChanged<double> onChanged,
    AppColors colors, {
    bool signed = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          SizedBox(
            width: 110,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: colors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 6,
                thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 13),
                activeTrackColor: colors.accent,
                inactiveTrackColor: colors.border,
                thumbColor: colors.bgCard,
                overlayColor: colors.accent.withOpacity(0.12),
              ),
              child: Slider(
                  value: value, min: min, max: max, onChanged: onChanged),
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(
              _sliderLabel(value, signed: signed),
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colors.accent,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Timer? _sliderTimer;

  void _onSliderChange() {
    _sliderTimer?.cancel();
    _sliderTimer = Timer(const Duration(milliseconds: 250), () {
      _triggerReprocess();
    });
    setState(() {});
  }

  Widget _buildActionButtons(AppColors colors, bool canUndo) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth > 400;
          return GridView.count(
            crossAxisCount: isWide ? 4 : 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 3.2,
            children: [
              actionButton(
                  '\uD83E\uDD16 Auto Analyze', _autoAnalyze, Colors.orange,
                  colors),
              actionButton('\uD83D\uDD17 Apply to All', _applyToAll,
                  colors.accent, colors, outlined: true),
              actionButton('\uD83D\uDD19 Rotate 90\u00B0', _rotate,
                  colors.accent, colors, outlined: true),
              actionButton('\uD83D\uDD19 Undo', canUndo ? _undo : null,
                  Colors.grey, colors, outlined: true, disabled: !canUndo),
              actionButton('\uD83D\uDCD5 Save PDF', _exportPdf,
                  const Color(0xFF34D399), colors, filled: true),
              actionButton('\uD83D\uDCE6 Download All ZIP', _exportZip,
                  const Color(0xFF0EA5A0), colors, filled: true),
              actionButton('\uD83D\uDCBE Download JPG', _downloadJpg,
                  colors.accent, colors, filled: true),
              actionButton('\uD83D\uDDD1\uFE0F New', _resetEverything,
                  const Color(0xFFF87171), colors, outlined: true),
            ],
          );
        },
      ),
    );
  }

  Widget _buildPageStrip(AppColors colors) {
    return SizedBox(
      height: 90,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        children: [
          ...List.generate(_pages.length, (i) {
            final isActive = i == _activeIndex;
            final p = _pages[i];
            return Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Stack(
                children: [
                  GestureDetector(
                    onTap: () {
                      if (_activeIndex == i) return;
                      _pushHistory();
                      _activeIndex = i;
                      _cropCorners = null;
                      _viewMode = ViewMode.scanned;
                      _cropMode = false;
                      setState(() {});
                    },
                    child: Container(
                      width: 58,
                      height: 78,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: isActive ? colors.accent : Colors.transparent,
                          width: 2,
                        ),
                        boxShadow: isActive
                            ? [
                                BoxShadow(
                                  color: colors.accent.withOpacity(0.2),
                                  blurRadius: 5,
                                  spreadRadius: 2,
                                ),
                              ]
                            : null,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: p.processedBytes != null
                            ? Image.memory(p.processedBytes!,
                                fit: BoxFit.cover)
                            : (p.originalBytes.isNotEmpty
                                ? Image.memory(p.originalBytes,
                                    fit: BoxFit.cover)
                                : Container(color: colors.bgSurface)),
                      ),
                    ),
                  ),
                  Positioned(
                    top: -6,
                    right: -6,
                    child: GestureDetector(
                      onTap: () => _deletePage(i),
                      child: Container(
                        width: 20,
                        height: 20,
                        decoration: const BoxDecoration(
                          color: Color(0xFFE03E4D),
                          shape: BoxShape.circle,
                        ),
                        child: const Center(
                          child: Text(
                            '\u00D7',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: GestureDetector(
              onTap: _pickImages,
              child: Container(
                width: 58,
                height: 78,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: colors.border, width: 2.5),
                ),
                child: const Center(
                  child: Text(
                    '+',
                    style:
                        TextStyle(fontSize: 24, fontWeight: FontWeight.w300),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoBar(AppColors colors, ScanPage p) {
    final res = p.originalImage != null
        ? '${p.originalImage!.width}x${p.originalImage!.height}'
        : '\u2014';
    final sizeKB = p.originalBytes.isNotEmpty
        ? '${(p.originalBytes.length / 1024).round()} KB'
        : '\u2014';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('\uD83D\uDCD0 $res',
              style: TextStyle(
                  fontSize: 10,
                  color: colors.textMuted,
                  fontFamily: 'monospace')),
          const SizedBox(width: 16),
          Text('\uD83D\uDCCF $sizeKB',
              style: TextStyle(
                  fontSize: 10,
                  color: colors.textMuted,
                  fontFamily: 'monospace')),
          const SizedBox(width: 16),
          Text('\uD83D\uDD50 \u2014',
              style: TextStyle(
                  fontSize: 10,
                  color: colors.textMuted,
                  fontFamily: 'monospace')),
        ],
      ),
    );
  }

  Widget _buildFooter(AppColors colors) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
      child: Text(
        '\u00A9 2026 Came-Scanner \u2014 Powered by Ali-Tools. All Rights Reserved.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          color: colors.textMuted,
          fontFamily: 'monospace',
        ),
      ),
    );
  }

  Widget _buildToast(AppColors colors) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
        decoration: BoxDecoration(
          color: colors.bgCard,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: const Color(0xFF333B55)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.55),
              blurRadius: 32,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Text(
          _toastMessage!,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: Colors.white,
            fontSize: 14,
          ),
        ),
      ),
    );
  }
}
