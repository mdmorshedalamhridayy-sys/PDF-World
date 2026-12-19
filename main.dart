import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart' as pdf_lib;
import 'package:pdf/widgets.dart' as pw;
import 'package:pdfx/pdfx.dart' as pdfx;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart' as sf;
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';

import 'admob_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AdMobService.initialize();
  runApp(const PdfWorldApp());
}

class PdfWorldApp extends StatefulWidget {
  const PdfWorldApp({super.key});
  static final ValueNotifier<ThemeMode> themeMode = ValueNotifier(ThemeMode.dark);
  static final ValueNotifier<String> language = ValueNotifier('English');
  @override
  State<PdfWorldApp> createState() => _PdfWorldAppState();
}

class _PdfWorldAppState extends State<PdfWorldApp> {
  @override
  void initState() {
    super.initState();
    _loadPreferences();
  }

  Future<void> _loadPreferences() async {
    final p = await SharedPreferences.getInstance();
    PdfWorldApp.themeMode.value = (p.getBool('darkTheme') ?? true) ? ThemeMode.dark : ThemeMode.light;
    PdfWorldApp.language.value = p.getString('language') ?? 'English';
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<ThemeMode>(
    valueListenable: PdfWorldApp.themeMode,
    builder: (_, mode, __) => MaterialApp(
      title: 'PDF World', debugShowCheckedModeBanner: false, themeMode: mode,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF6654D9)), useMaterial3: true),
      darkTheme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: const Color(0xFF0B1020), colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF8B78FF), brightness: Brightness.dark), useMaterial3: true),
      home: const HomeScreen(),
    ),
  );
}

class PdfTool {
  final String title, subtitle;
  final IconData icon;
  final Future<void> Function() action;
  const PdfTool(this.title, this.subtitle, this.icon, this.action);
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _busy = false;
  String _status = 'Choose a PDF tool to begin.';
  BannerAd? _banner;
  bool _bannerLoaded = false;
  List<String> _recent = [];

  @override
  void initState() { super.initState(); _loadRecent(); _loadBanner(); }
  void _loadBanner() {
    _banner = BannerAd(adUnitId: AdMobService.bannerId, request: const AdRequest(), size: AdSize.banner,
      listener: BannerAdListener(onAdLoaded: (_) { if (mounted) setState(() => _bannerLoaded = true); }, onAdFailedToLoad: (ad, e) { ad.dispose(); debugPrint('Banner: $e'); } ))..load();
  }
  @override
  void dispose() { _banner?.dispose(); super.dispose(); }

  Future<void> _loadRecent() async { final p = await SharedPreferences.getInstance(); if (mounted) setState(() => _recent = p.getStringList('recent') ?? []); }
  Future<Directory> _outDir() async { final base = await getApplicationDocumentsDirectory(); final d = Directory('${base.path}/PDF_World'); if (!await d.exists()) await d.create(recursive: true); return d; }
  String _safe(String s) => s.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_').replaceAll(RegExp(r'_+'), '_');
  Future<File> _save(Uint8List bytes, String name) async { final d = await _outDir(); final f = File('${d.path}/${_safe(name)}_${DateTime.now().millisecondsSinceEpoch}.pdf'); await f.writeAsBytes(bytes, flush: true); await _register(f); return f; }
  Future<void> _register(File f) async { final p = await SharedPreferences.getInstance(); _recent.remove(f.path); _recent.insert(0, f.path); if (_recent.length > 30) _recent = _recent.take(30).toList(); await p.setStringList('recent', _recent); if (mounted) setState(() => _status = 'Saved: ${f.uri.pathSegments.last}'); AdMobService.onPdfOperationCompleted(); }
  void _msg(String s) { if (!mounted) return; ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(s), behavior: SnackBarBehavior.floating)); }
  Future<void> _run(Future<void> Function() fn) async { if (_busy) return; setState(() { _busy = true; _status = 'Processing…'; }); try { await fn(); } catch (e) { _msg('Could not complete: $e'); setState(() => _status = 'Operation failed.'); } finally { if (mounted) setState(() => _busy = false); } }
  Future<List<PlatformFile>> _pickPdfs({bool multiple = false}) async { final r = await FilePicker.platform.pickFiles(type: FileType.custom, allowedExtensions: ['pdf'], allowMultiple: multiple, withData: false); return r?.files.where((f) => f.path != null).toList() ?? []; }
  Future<File?> _pickOnePdf() async { final f = await _pickPdfs(); return f.isEmpty ? null : File(f.first.path!); }
  Future<String?> _ask(String title, {String hint = '', bool secret = false}) async { final c = TextEditingController(); final result = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(title: Text(title), content: TextField(controller: c, obscureText: secret, autofocus: true, decoration: InputDecoration(hintText: hint, border: const OutlineInputBorder())), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, c.text.trim()), child: const Text('Continue'))])); c.dispose(); return result; }
  Future<void> _imagesToPdf() async { final xs = await ImagePicker().pickMultiImage(imageQuality: 92); if (xs.isEmpty) return; final doc = pw.Document(); for (final x in xs) { final b = await x.readAsBytes(); doc.addPage(pw.Page(pageFormat: pdf_lib.PdfPageFormat.a4, margin: const pw.EdgeInsets.all(18), build: (_) => pw.Center(child: pw.Image(pw.MemoryImage(b), fit: pw.BoxFit.contain)))); } final f = await _save(await doc.save(), 'Images_to_PDF'); _msg('Created ${f.uri.pathSegments.last}'); }
  Future<void> _scanner() async { final x = await ImagePicker().pickImage(source: ImageSource.camera, imageQuality: 90); if (x == null) return; final b = await x.readAsBytes(); final doc = pw.Document(); doc.addPage(pw.Page(pageFormat: pdf_lib.PdfPageFormat.a4, build: (_) => pw.Center(child: pw.Image(pw.MemoryImage(b), fit: pw.BoxFit.contain)))); await _save(await doc.save(), 'Scanned_Document'); }
  Future<void> _textToPdf() async { final title = TextEditingController(text: 'My Document'); final body = TextEditingController(); final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Text to PDF'), content: SizedBox(width: 500, child: Column(mainAxisSize: MainAxisSize.min, children: [TextField(controller: title, decoration: const InputDecoration(labelText: 'Document title')), const SizedBox(height: 12), TextField(controller: body, minLines: 5, maxLines: 9, decoration: const InputDecoration(labelText: 'Enter or paste text', border: OutlineInputBorder()))])), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Create'))])); final t = title.text.trim(), b = body.text.trim(); title.dispose(); body.dispose(); if (ok != true || b.isEmpty) return; final d = pw.Document(); d.addPage(pw.MultiPage(pageFormat: pdf_lib.PdfPageFormat.a4, build: (_) => [pw.Text(t.isEmpty ? 'Document' : t, style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)), pw.SizedBox(height: 16), pw.Text(b, style: const pw.TextStyle(fontSize: 12, lineSpacing: 4))])); await _save(await d.save(), t.isEmpty ? 'Text_Document' : t); }
  Future<void> _merge() async { final fs = await _pickPdfs(multiple: true); if (fs.length < 2) { _msg('Select at least two PDF files.'); return; } final out = sf.PdfDocument(); try { for (final f in fs) { final src = sf.PdfDocument(inputBytes: await File(f.path!).readAsBytes()); try { for (int i = 0; i < src.pages.count; i++) { final page = src.pages[i]; out.pageSettings.size = page.size; out.pages.add().graphics.drawPdfTemplate(page.createTemplate(), Offset.zero, page.size); } } finally { src.dispose(); } } await _save(Uint8List.fromList(await out.save()), 'Merged_PDF'); } finally { out.dispose(); } }
  Future<void> _split() async { final f = await _pickOnePdf(); if (f == null) return; final doc = sf.PdfDocument(inputBytes: await f.readAsBytes()); try { final n = doc.pages.count; final range = await _ask('Split page range', hint: 'Example: 1-3'); if (range == null) return; final m = RegExp(r'^(\d+)\s*-\s*(\d+)$').firstMatch(range); if (m == null) { _msg('Enter a range like 1-3.'); return; } final start = int.parse(m.group(1)!) - 1, end = int.parse(m.group(2)!) - 1; if (start < 0 || end < start || end >= n) { _msg('Page range must be between 1 and $n.'); return; } final out = sf.PdfDocument(); try { for (int i = start; i <= end; i++) { final page = doc.pages[i]; out.pageSettings.size = page.size; out.pages.add().graphics.drawPdfTemplate(page.createTemplate(), Offset.zero, page.size); } await _save(Uint8List.fromList(await out.save()), 'Split_Pages_${start + 1}_to_${end + 1}'); } finally { out.dispose(); } } finally { doc.dispose(); } }
  Future<void> _rotate() async { final f = await _pickOnePdf(); if (f == null) return; final doc = sf.PdfDocument(inputBytes: await f.readAsBytes()); try { for (int i = 0; i < doc.pages.count; i++) { doc.pages[i].rotation = sf.PdfPageRotateAngle.rotateAngle90; } await _save(Uint8List.fromList(await doc.save()), 'Rotated_PDF'); } finally { doc.dispose(); } }
  Future<void> _stamp({required bool number}) async { final f = await _pickOnePdf(); if (f == null) return; final value = await _ask(number ? 'Starting page number' : 'Watermark text', hint: number ? '1' : 'CONFIDENTIAL'); if (value == null || value.isEmpty) return; final doc = sf.PdfDocument(inputBytes: await f.readAsBytes()); try { final font = sf.PdfStandardFont(sf.PdfFontFamily.helvetica, number ? 10 : 28); for (int i = 0; i < doc.pages.count; i++) { final page = doc.pages[i]; final size = page.getClientSize(); page.graphics.drawString(number ? '${(int.tryParse(value) ?? 1) + i}' : value, font, brush: sf.PdfBrushes.red, bounds: Rect.fromLTWH(number ? size.width - 70 : 30, number ? size.height - 35 : size.height / 2, number ? 60 : size.width - 60, 40), format: sf.PdfStringFormat(alignment: number ? sf.PdfTextAlignment.right : sf.PdfTextAlignment.center)); } await _save(Uint8List.fromList(await doc.save()), number ? 'Numbered_PDF' : 'Watermarked_PDF'); } finally { doc.dispose(); } }
  Future<void> _protect() async { final f = await _pickOnePdf(); if (f == null) return; final pass = await _ask('Set PDF password', hint: 'Enter password', secret: true); if (pass == null || pass.isEmpty) return; final doc = sf.PdfDocument(inputBytes: await f.readAsBytes()); try { doc.security.userPassword = pass; doc.security.ownerPassword = pass; doc.security.algorithm = sf.PdfEncryptionAlgorithm.aesx256Bit; await _save(Uint8List.fromList(await doc.save()), 'Protected_PDF'); } finally { doc.dispose(); } }
  Future<void> _unlock() async { final f = await _pickOnePdf(); if (f == null) return; final pass = await _ask('Unlock PDF', hint: 'Enter existing password', secret: true); if (pass == null) return; final doc = sf.PdfDocument(inputBytes: await f.readAsBytes(), password: pass); try { doc.security.userPassword = ''; doc.security.ownerPassword = ''; await _save(Uint8List.fromList(await doc.save()), 'Unlocked_PDF'); } finally { doc.dispose(); } }
  Future<void> _pdfToText() async { final f = await _pickOnePdf(); if (f == null) return; final doc = sf.PdfDocument(inputBytes: await f.readAsBytes()); try { final text = sf.PdfTextExtractor(doc).extractText(); final dir = await _outDir(); final output = File('${dir.path}/Extracted_Text_${DateTime.now().millisecondsSinceEpoch}.txt'); await output.writeAsString(text.isEmpty ? 'No selectable text found. Try OCR on a scanned PDF.' : text, flush: true); AdMobService.onPdfOperationCompleted(); _msg('Text extracted. Choose where to share the TXT file.'); await Share.shareXFiles([XFile(output.path)], text: 'Text extracted with PDF World'); } finally { doc.dispose(); } }
  Future<void> _ocrImage() async { final x = await ImagePicker().pickImage(source: ImageSource.gallery); if (x == null) return; final recognizer = TextRecognizer(script: TextRecognitionScript.latin); try { final result = await recognizer.processImage(InputImage.fromFilePath(x.path)); final pdf = pw.Document(); pdf.addPage(pw.MultiPage(build: (_) => [pw.Text('OCR Result', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)), pw.SizedBox(height: 12), pw.Text(result.text.isEmpty ? 'No text detected.' : result.text)])); await _save(await pdf.save(), 'OCR_Result'); } finally { await recognizer.close(); } }

  Future<void> _deletePages() async { final f = await _pickOnePdf(); if (f == null) return; final doc = sf.PdfDocument(inputBytes: await f.readAsBytes()); try { final count = doc.pages.count; final value = await _ask('Pages to delete', hint: 'Example: 2-4'); if (value == null) return; final m = RegExp(r'^(\d+)\s*-\s*(\d+)$').firstMatch(value); if (m == null) { _msg('Enter a range like 2-4.'); return; } final a = int.parse(m.group(1)!) - 1, b = int.parse(m.group(2)!) - 1; if (a < 0 || b < a || b >= count || b - a + 1 >= count) { _msg('Choose a valid range and keep at least one page.'); return; } for (int i = b; i >= a; i--) { doc.pages.removeAt(i); } await _save(Uint8List.fromList(await doc.save()), 'Pages_Removed'); } finally { doc.dispose(); } }
  Future<void> _reorderPages() async { final f = await _pickOnePdf(); if (f == null) return; final src = sf.PdfDocument(inputBytes: await f.readAsBytes()); try { final n = src.pages.count; final value = await _ask('New page order', hint: 'Example: 3,1,2'); if (value == null) return; final order = value.split(',').map((e) => int.tryParse(e.trim())).toList(); if (order.length != n || order.any((e) => e == null || e < 1 || e > n) || order.toSet().length != n) { _msg('Enter every page number once. Expected $n numbers.'); return; } final out = sf.PdfDocument(); try { for (final p in order) { final page = src.pages[p! - 1]; out.pageSettings.size = page.size; out.pages.add().graphics.drawPdfTemplate(page.createTemplate(), Offset.zero, page.size); } await _save(Uint8List.fromList(await out.save()), 'Reordered_PDF'); } finally { out.dispose(); } } finally { src.dispose(); } }
  Future<void> _ocrPdf() async { final f = await _pickOnePdf(); if (f == null) return; final source = await pdfx.PdfDocument.openFile(f.path); final recognizer = TextRecognizer(script: TextRecognitionScript.latin); final buffer = StringBuffer(); try { final dir = await getTemporaryDirectory(); for (int i = 1; i <= source.pagesCount; i++) { final page = await source.getPage(i); try { final rendered = await page.render(width: page.width * 1.4, height: page.height * 1.4, format: pdfx.PdfPageImageFormat.png); if (rendered != null) { final imageFile = File('${dir.path}/pdfworld_ocr_$i.png'); await imageFile.writeAsBytes(rendered.bytes, flush: true); final result = await recognizer.processImage(InputImage.fromFilePath(imageFile.path)); buffer.writeln('Page $i\n${result.text}\n'); await imageFile.delete(); } } finally { await page.close(); } } final out = pw.Document(); out.addPage(pw.MultiPage(build: (_) => [pw.Text('OCR Result', style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)), pw.SizedBox(height: 12), pw.Text(buffer.toString().trim().isEmpty ? 'No text detected.' : buffer.toString())])); await _save(await out.save(), 'OCR_PDF_Result'); } finally { await recognizer.close(); await source.close(); } }

  Future<void> _pdfToImages() async { final f = await _pickOnePdf(); if (f == null) return; final source = await pdfx.PdfDocument.openFile(f.path); final images = <XFile>[]; try { final dir = await _outDir(); for (int i = 1; i <= source.pagesCount; i++) { final page = await source.getPage(i); try { final rendered = await page.render(width: page.width * 1.5, height: page.height * 1.5, format: pdfx.PdfPageImageFormat.png); if (rendered != null) { final imageFile = File('${dir.path}/page_${i}_${DateTime.now().millisecondsSinceEpoch}.png'); await imageFile.writeAsBytes(rendered.bytes, flush: true); images.add(XFile(imageFile.path)); } } finally { await page.close(); } } if (images.isNotEmpty) { _msg('Rendered ${images.length} page image(s). Choose where to share them.'); await Share.shareXFiles(images, text: 'PDF pages exported by PDF World'); } } finally { await source.close(); } }
  Future<void> _sign() async { final f = await _pickOnePdf(); if (f == null) return; final sig = await _ask('Add typed signature', hint: 'Your full name'); if (sig == null || sig.isEmpty) return; final doc = sf.PdfDocument(inputBytes: await f.readAsBytes()); try { final page = doc.pages[doc.pages.count - 1]; final size = page.getClientSize(); page.graphics.drawString('Signed: $sig', sf.PdfStandardFont(sf.PdfFontFamily.helvetica, 16, style: sf.PdfFontStyle.italic), brush: sf.PdfBrushes.blue, bounds: Rect.fromLTWH(35, size.height - 65, size.width - 70, 30)); page.graphics.drawLine(sf.PdfPen(sf.PdfColor(30, 80, 180)), Offset(35, size.height - 32), Offset(230, size.height - 32)); await _save(Uint8List.fromList(await doc.save()), 'Signed_PDF'); } finally { doc.dispose(); } }
  Future<void> _addText() async { final f = await _pickOnePdf(); if (f == null) return; final txt = await _ask('Add text to first page', hint: 'Enter text'); if (txt == null || txt.isEmpty) return; final doc = sf.PdfDocument(inputBytes: await f.readAsBytes()); try { doc.pages[0].graphics.drawString(txt, sf.PdfStandardFont(sf.PdfFontFamily.helvetica, 14), brush: sf.PdfBrushes.blue, bounds: const Rect.fromLTWH(40, 50, 500, 35)); await _save(Uint8List.fromList(await doc.save()), 'Edited_PDF'); } finally { doc.dispose(); } }
  Future<void> _openPdf() async { final f = await _pickOnePdf(); if (f != null) await Navigator.push(context, MaterialPageRoute(builder: (_) => PdfViewScreen(file: f))); }
  Future<void> _openRecent(String path) async { final f = File(path); if (!await f.exists()) { _msg('File not found.'); return; } await Navigator.push(context, MaterialPageRoute(builder: (_) => PdfViewScreen(file: f))); }
  Future<void> _share(String path) async { final f = File(path); if (await f.exists()) await Share.shareXFiles([XFile(path)], text: 'Created with PDF World'); }
  Future<void> _print(String path) async { final f = File(path); if (await f.exists()) await Printing.layoutPdf(onLayout: (_) async => f.readAsBytes()); }
  Future<void> _watchRewarded() async { await AdMobService.showRewarded(onReward: () { AdMobService.grantAdFreeOperation(); _msg('Reward received: your next interstitial ad is skipped.'); }, onUnavailable: () => _msg('Rewarded ad is unavailable. Please try again later.')); }
  Future<void> _settings() async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())); if (mounted) setState(() {}); }

  List<PdfTool> get _tools => [
    PdfTool('JPG / Images to PDF', 'Convert multiple images into one PDF', Icons.image_outlined, _imagesToPdf),
    PdfTool('PDF Scanner', 'Capture a page with your camera', Icons.document_scanner_outlined, _scanner),
    PdfTool('Text to PDF', 'Create a PDF from typed text', Icons.text_fields, _textToPdf),
    PdfTool('Merge PDF', 'Combine multiple PDF files', Icons.call_merge, _merge),
    PdfTool('Split PDF', 'Extract a selected page range', Icons.content_cut, _split),
    PdfTool('Delete PDF pages', 'Remove a selected page range', Icons.delete_outline, _deletePages),
    PdfTool('Reorder PDF pages', 'Rebuild pages in a custom order', Icons.swap_vert, _reorderPages),
    PdfTool('Rotate PDF', 'Rotate all pages by 90 degrees', Icons.rotate_right, _rotate),
    PdfTool('Re-save PDF', 'Rebuild the document; size reduction is not guaranteed', Icons.compress, _compress),
    PdfTool('Add Watermark', 'Stamp text on every page', Icons.branding_watermark_outlined, () => _stamp(number: false)),
    PdfTool('Page Numbers', 'Add page numbers to every page', Icons.format_list_numbered, () => _stamp(number: true)),
    PdfTool('Protect PDF', 'Encrypt a PDF with a password', Icons.lock_outline, _protect),
    PdfTool('Unlock PDF', 'Remove password from a file you can access', Icons.lock_open, _unlock),
    PdfTool('PDF to Text', 'Extract selectable text into a PDF', Icons.notes, _pdfToText),
    PdfTool('PDF to JPG / PNG', 'Render each page as an image', Icons.photo_library_outlined, _pdfToImages),
    PdfTool('OCR Image to PDF', 'Recognize supported Latin-script text in an image', Icons.text_snippet, _ocrImage),
    PdfTool('OCR Scanned PDF', 'Recognize supported Latin-script text in scanned pages', Icons.document_scanner, _ocrPdf),
    PdfTool('Sign PDF', 'Add a typed signature to the last page', Icons.draw_outlined, _sign),
    PdfTool('Edit / Add Text', 'Place new text on the first page', Icons.edit_document, _addText),
    PdfTool('Open / View PDF', 'Read a PDF with page navigation', Icons.picture_as_pdf, _openPdf),
  ];
  Future<void> _compress() async { final f = await _pickOnePdf(); if (f == null) return; final doc = sf.PdfDocument(inputBytes: await f.readAsBytes()); try { await _save(Uint8List.fromList(await doc.save()), 'Optimized_PDF'); _msg('PDF re-saved. File size may vary depending on its contents.'); } finally { doc.dispose(); } }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Row(children: [Icon(Icons.picture_as_pdf, color: Color(0xFF9D8BFF)), SizedBox(width: 9), Text('PDF World', style: TextStyle(fontWeight: FontWeight.w800))]), actions: [IconButton(onPressed: _busy ? null : _settings, icon: const Icon(Icons.settings_outlined), tooltip: 'Settings')]),
    body: SafeArea(child: Column(children: [Expanded(child: ListView(padding: const EdgeInsets.all(16), children: [Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF452A91), Color(0xFF153D66)]), borderRadius: BorderRadius.circular(22)), child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Your all-in-one PDF toolkit', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)), SizedBox(height: 7), Text('Work with documents offline. Your files stay on your device unless you share them.') ])), const SizedBox(height: 14), if (_busy) const LinearProgressIndicator(), Text(_status, style: TextStyle(color: Theme.of(context).colorScheme.secondary)), const SizedBox(height: 6), Align(alignment: Alignment.centerLeft, child: TextButton.icon(onPressed: _busy ? null : _watchRewarded, icon: const Icon(Icons.play_circle_outline), label: const Text('Watch ad to skip the next interstitial'))), const SizedBox(height: 8), const Text('PDF TOOLS', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2)), const SizedBox(height: 8), ..._tools.map((t) => Card(child: ListTile(minVerticalPadding: 8, leading: CircleAvatar(child: Icon(t.icon)), title: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text(t.subtitle), trailing: const Icon(Icons.chevron_right), onTap: _busy ? null : () => _run(t.action)))), const SizedBox(height: 18), Row(children: [const Expanded(child: Text('Recent files', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold))), TextButton(onPressed: () async { final p = await SharedPreferences.getInstance(); await p.remove('recent'); setState(() => _recent = []); }, child: const Text('Clear'))]), if (_recent.isEmpty) const Text('Your created PDFs will appear here.', style: TextStyle(color: Colors.grey)) else ..._recent.map((p) => Card(child: ListTile(leading: const Icon(Icons.picture_as_pdf), title: Text(p.split('/').last, maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => _openRecent(p), trailing: PopupMenuButton<String>(onSelected: (v) => v == 'share' ? _share(p) : _print(p), itemBuilder: (_) => const [PopupMenuItem(value: 'share', child: Text('Share')), PopupMenuItem(value: 'print', child: Text('Print'))]))))])), if (_bannerLoaded && _banner != null) SizedBox(height: _banner!.size.height.toDouble(), width: _banner!.size.width.toDouble(), child: AdWidget(ad: _banner!))])));
}

class PdfViewScreen extends StatelessWidget {
  final File file;
  const PdfViewScreen({super.key, required this.file});
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: Text(file.uri.pathSegments.last, maxLines: 1, overflow: TextOverflow.ellipsis), actions: [IconButton(onPressed: () => OpenFilex.open(file.path), icon: const Icon(Icons.open_in_new))]), body: SfPdfViewer.file(file));
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}
class _SettingsScreenState extends State<SettingsScreen> {
  bool _dark = true;
  String _language = 'English';
  @override
  void initState() { super.initState(); _dark = PdfWorldApp.themeMode.value == ThemeMode.dark; _language = PdfWorldApp.language.value; }
  Future<void> _save() async { final p = await SharedPreferences.getInstance(); await p.setBool('darkTheme', _dark); await p.setString('language', _language); PdfWorldApp.themeMode.value = _dark ? ThemeMode.dark : ThemeMode.light; PdfWorldApp.language.value = _language; if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings saved'))); }
  @override
  Widget build(BuildContext context) => Scaffold(appBar: AppBar(title: const Text('Settings')), body: ListView(padding: const EdgeInsets.all(16), children: [const Text('APPEARANCE', style: TextStyle(fontWeight: FontWeight.bold)), SwitchListTile(title: const Text('Dark theme'), subtitle: const Text('Use the premium dark interface'), value: _dark, onChanged: (v) => setState(() => _dark = v)), const Divider(), const Text('PREFERRED LANGUAGE', style: TextStyle(fontWeight: FontWeight.bold)), DropdownButtonFormField<String>(value: _language, items: const [DropdownMenuItem(value: 'English', child: Text('English')), DropdownMenuItem(value: 'বাংলা', child: Text('বাংলা'))], onChanged: (v) => setState(() => _language = v ?? 'English')), const SizedBox(height: 18), FilledButton.icon(onPressed: _save, icon: const Icon(Icons.save), label: const Text('Save settings')), const Divider(height: 32), const Text('AD SETTINGS', style: TextStyle(fontWeight: FontWeight.bold)), const ListTile(leading: Icon(Icons.ads_click), title: Text('Google AdMob'), subtitle: Text('Banner, frequency-limited interstitial and rewarded ad placements. Test ads are used by default; live ads require an eligible AdMob setup.')), const ListTile(leading: Icon(Icons.wifi_off), title: Text('Offline-first processing'), subtitle: Text('Core document operations run locally. Cloud conversion and online OCR need a separately configured secure backend.')), const Divider(), const ListTile(leading: Icon(Icons.privacy_tip_outlined), title: Text('Privacy'), subtitle: Text('PDFs are stored in the app-private PDF_World folder. Files are shared only when you choose Share.')), const ListTile(leading: Icon(Icons.info_outline), title: Text('PDF World'), subtitle: Text('Version 1.0.0 · Android · UI language selector is a preference only in this build')),  ]));
}
