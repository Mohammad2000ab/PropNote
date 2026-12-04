import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

late Database db;
typedef Rec = Map<String, Object?>;
const red = Color(0xFFEF394E);
const types = ['فروش', 'رهن و اجاره', 'اجاره'];
const statuses = ['فعال', 'فروخته شد', 'اجاره رفت', 'لغو'];
const docs = ['سند شش‌دانگ', 'تک‌برگ', 'قولنامه‌ای', 'وکالتی', 'سند اداری', 'نامشخص'];
const pCols = [
  'code', 'type', 'city', 'region', 'address', 'area', 'beds', 'baths', 'floor', 'floors', 'age',
  'docType', 'price', 'rent', 'parking', 'storage', 'elevator', 'mapUrl', 'owner', 'ownerPhone',
  'status', 'notes', 'media'
];
const cCols = ['name', 'phone', 'need', 'budget', 'notes'];

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  db = await openDatabase(
    p.join(await getDatabasesPath(), 'estate.db'),
    version: 2,
    onCreate: (d, v) async {
      final pc = pCols.map((c) => '$c TEXT').join(',');
      final cc = cCols.map((c) => '$c TEXT').join(',');
      await d.execute('CREATE TABLE props(id INTEGER PRIMARY KEY AUTOINCREMENT, $pc, fav INTEGER DEFAULT 0)');
      await d.execute('CREATE TABLE clients(id INTEGER PRIMARY KEY AUTOINCREMENT, $cc)');
    },
    onUpgrade: (d, o, n) async {
      if (o < 2) {
        for (final c in pCols) {
          try {
            await d.execute('ALTER TABLE props ADD COLUMN $c TEXT');
          } catch (_) {}
        }
        try {
          await d.execute('ALTER TABLE props ADD COLUMN fav INTEGER DEFAULT 0');
        } catch (_) {}
      }
    },
  );
  runApp(const App());
}

// ---------- helpers ----------
String v(Rec r, String k) => (r[k] ?? '').toString();
String fa(Object? s) => (s ?? '')
    .toString()
    .replaceAllMapped(RegExp(r'[0-9]'), (m) => '۰۱۲۳۴۵۶۷۸۹'[int.parse(m[0]!)]);
int? num_(Object? s) {
  var t = (s ?? '').toString();
  const f = '۰۱۲۳۴۵۶۷۸۹';
  const a = '٠١٢٣٤٥٦٧٨٩';
  for (var i = 0; i < 10; i++) {
    t = t.replaceAll(f[i], '$i').replaceAll(a[i], '$i');
  }
  t = t.replaceAll(RegExp(r'[^0-9]'), '');
  return t.isEmpty ? null : int.parse(t);
}

String short(int n) {
  if (n >= 1000000000) {
    final x = n / 1000000000;
    final s = x.toStringAsFixed(x == x.roundToDouble() ? 0 : 1).replaceAll('.', '٫');
    return '${fa(s)} میلیارد';
  }
  if (n >= 1000000) return '${fa((n / 1000000).round())} میلیون';
  return fa(n);
}

String priceText(Rec r) {
  final pr = num_(r['price']), rn = num_(r['rent']);
  if (v(r, 'type') == 'فروش') return pr == null ? 'توافقی' : '${short(pr)} تومان';
  final parts = <String>[];
  if (pr != null) parts.add('رهن ${short(pr)}');
  if (rn != null) parts.add('اجاره ${short(rn)}');
  return parts.isEmpty ? 'توافقی' : parts.join(' | ');
}

List<List<String>> mediaOf(Rec r) => v(r, 'media')
    .split('\n')
    .where((e) => e.length > 2 && e[1] == '|')
    .map((e) => [e.substring(0, 1), e.substring(2)])
    .toList();

void dial(String n) => launchUrl(Uri.parse('tel:$n'));

Widget cover(Rec r, {double h = 190}) {
  final m = mediaOf(r).where((e) => e[0] == 'i' && File(e[1]).existsSync());
  if (m.isNotEmpty) {
    return Image.file(File(m.first[1]), height: h, width: double.infinity, fit: BoxFit.cover, cacheWidth: 900);
  }
  return Container(
      height: h,
      width: double.infinity,
      color: const Color(0xFFE9EBEF),
      alignment: Alignment.center,
      child: const Icon(Icons.apartment, size: 56, color: Colors.black26));
}

Widget tag(String t, Color c) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(8)),
      child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w700)),
    );

Widget spec(IconData i, String t) => Padding(
      padding: const EdgeInsetsDirectional.only(end: 14),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(i, size: 16, color: Colors.black45),
        const SizedBox(width: 4),
        Text(t, style: const TextStyle(fontSize: 12, color: Colors.black54)),
      ]),
    );

List<Widget> specs(Rec r) => [
      if (v(r, 'area').isNotEmpty) spec(Icons.straighten, '${fa(v(r, 'area'))} متر'),
      if (v(r, 'beds').isNotEmpty) spec(Icons.bed_outlined, '${fa(v(r, 'beds'))} خواب'),
      if (v(r, 'floor').isNotEmpty) spec(Icons.stairs_outlined, 'طبقه ${fa(v(r, 'floor'))}'),
      if (v(r, 'age').isNotEmpty) spec(Icons.calendar_today_outlined, '${fa(v(r, 'age'))} ساله'),
    ];

String titleOf(Rec r) {
  final t = [v(r, 'city'), v(r, 'region')].where((e) => e.isNotEmpty).join('، ');
  return t.isNotEmpty ? t : (v(r, 'address').isNotEmpty ? v(r, 'address') : 'ملک بدون عنوان');
}

BoxDecoration cardBox() => BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, 3))],
    );

// ---------- filter model ----------
class Flt {
  String type = 'همه', status = 'همه', sort = 'جدیدترین';
  String? region, city;
  int? pMin, pMax, aMin, aMax, fMin, fMax;
  int beds = 0;
  bool parking = false, storage = false, elevator = false, withMedia = false, onlyFav = false;
  Flt copy() => Flt()
    ..type = type
    ..status = status
    ..sort = sort
    ..region = region
    ..city = city
    ..pMin = pMin
    ..pMax = pMax
    ..aMin = aMin
    ..aMax = aMax
    ..fMin = fMin
    ..fMax = fMax
    ..beds = beds
    ..parking = parking
    ..storage = storage
    ..elevator = elevator
    ..withMedia = withMedia
    ..onlyFav = onlyFav;
  int get count => [
        type != 'همه',
        status != 'همه',
        region != null,
        city != null,
        pMin != null || pMax != null,
        aMin != null || aMax != null,
        fMin != null || fMax != null,
        beds > 0,
        parking,
        storage,
        elevator,
        withMedia,
        onlyFav
      ].where((e) => e).length;
}

// ---------- app ----------
class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'دفتر املاک',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          fontFamily: 'Vazir',
          colorScheme: ColorScheme.fromSeed(seedColor: red, primary: red),
          scaffoldBackgroundColor: const Color(0xFFF2F3F5),
          appBarTheme: const AppBarTheme(
              backgroundColor: Colors.white, foregroundColor: Colors.black87, elevation: 0, scrolledUnderElevation: 0),
        ),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Home(),
      );
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  int i = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
        body: IndexedStack(index: i, children: const [PropsPage(), ClientsPage(), AboutPage()]),
        bottomNavigationBar: NavigationBar(
          backgroundColor: Colors.white,
          selectedIndex: i,
          onDestinationSelected: (x) => setState(() => i = x),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.apartment_outlined), selectedIcon: Icon(Icons.apartment), label: 'املاک'),
            NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'مشتری‌ها'),
            NavigationDestination(icon: Icon(Icons.info_outline), selectedIcon: Icon(Icons.info), label: 'درباره'),
          ],
        ),
      );
}

// ---------- properties list ----------
class PropsPage extends StatefulWidget {
  const PropsPage({super.key});
  @override
  State<PropsPage> createState() => _PropsPageState();
}

class _PropsPageState extends State<PropsPage> {
  List<Rec> rows = [];
  String q = '';
  Flt f = Flt();

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await db.query('props');
    if (mounted) setState(() => rows = r);
  }

  bool ok(Rec r) {
    bool inR(int? x, int? lo, int? hi) {
      if (lo == null && hi == null) return true;
      if (x == null) return false;
      return (lo == null || x >= lo) && (hi == null || x <= hi);
    }

    if (f.type != 'همه' && v(r, 'type') != f.type) return false;
    if (f.status != 'همه' && v(r, 'status') != f.status) return false;
    if (f.region != null && v(r, 'region') != f.region) return false;
    if (f.city != null && v(r, 'city') != f.city) return false;
    if (!inR(num_(r['price']), f.pMin, f.pMax)) return false;
    if (!inR(num_(r['area']), f.aMin, f.aMax)) return false;
    if (!inR(num_(r['floor']), f.fMin, f.fMax)) return false;
    if (f.beds > 0) {
      final b = num_(r['beds']) ?? 0;
      if (f.beds >= 4 ? b < 4 : b != f.beds) return false;
    }
    if (f.parking && v(r, 'parking') != '1') return false;
    if (f.storage && v(r, 'storage') != '1') return false;
    if (f.elevator && v(r, 'elevator') != '1') return false;
    if (f.onlyFav && r['fav'] != 1) return false;
    if (f.withMedia && mediaOf(r).isEmpty) return false;
    if (q.isNotEmpty && !pCols.any((c) => c != 'media' && v(r, c).contains(q))) return false;
    return true;
  }

  List<Rec> get shown {
    final l = rows.where(ok).toList();
    const big = 1 << 60;
    int pr(Rec r) => num_(r['price']) ?? big;
    l.sort((a, b) {
      switch (f.sort) {
        case 'ارزان‌ترین':
          return pr(a).compareTo(pr(b));
        case 'گران‌ترین':
          return (num_(b['price']) ?? 0).compareTo(num_(a['price']) ?? 0);
        case 'بیشترین متراژ':
          return (num_(b['area']) ?? 0).compareTo(num_(a['area']) ?? 0);
        default:
          return (b['id'] as int).compareTo(a['id'] as int);
      }
    });
    return l;
  }

  Future<void> openFilter() async {
    final regions = rows.map((r) => v(r, 'region')).where((e) => e.isNotEmpty).toSet().toList()..sort();
    final cities = rows.map((r) => v(r, 'city')).where((e) => e.isNotEmpty).toSet().toList()..sort();
    final g = f.copy();
    final cs = <String, TextEditingController>{
      'pMin': TextEditingController(text: g.pMin?.toString() ?? ''),
      'pMax': TextEditingController(text: g.pMax?.toString() ?? ''),
      'aMin': TextEditingController(text: g.aMin?.toString() ?? ''),
      'aMax': TextEditingController(text: g.aMax?.toString() ?? ''),
      'fMin': TextEditingController(text: g.fMin?.toString() ?? ''),
      'fMax': TextEditingController(text: g.fMax?.toString() ?? ''),
    };
    final res = await showModalBottomSheet<Flt>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => StatefulBuilder(builder: (ctx, set) {
        Widget group(String t, List<String> opts, String cur, void Function(String) on) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(t, style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 4, children: [
                  for (final o in opts)
                    ChoiceChip(
                      label: Text(fa(o)),
                      selected: cur == o,
                      selectedColor: const Color(0xFFFFE3E7),
                      onSelected: (_) => set(() => on(o)),
                    ),
                ]),
              ]),
            );
        Widget range(String t, String lo, String hi, String unit) => Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('$t ($unit)', style: const TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                Row(children: [
                  for (final k in [lo, hi]) ...[
                    Expanded(
                      child: TextField(
                        controller: cs[k],
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                            hintText: k == lo ? 'از' : 'تا',
                            isDense: true,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10))),
                      ),
                    ),
                    if (k == lo) const SizedBox(width: 10),
                  ]
                ]),
              ]),
            );
        Widget sw(String t, bool val, void Function(bool) on) => SwitchListTile(
            dense: true, contentPadding: EdgeInsets.zero, title: Text(t), value: val, onChanged: (x) => set(() => on(x)));
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * .86,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
                child: Row(children: [
                  const Text('فیلتر و مرتب‌سازی', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const Spacer(),
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, Flt()),
                      child: const Text('حذف همه', style: TextStyle(color: red))),
                ]),
              ),
              Expanded(
                child: ListView(padding: const EdgeInsets.all(16), children: [
                  group('مرتب‌سازی', ['جدیدترین', 'ارزان‌ترین', 'گران‌ترین', 'بیشترین متراژ'], g.sort, (x) => g.sort = x),
                  group('نوع معامله', ['همه', ...types], g.type, (x) => g.type = x),
                  group('وضعیت', ['همه', ...statuses], g.status, (x) => g.status = x),
                  if (cities.isNotEmpty) group('شهر', ['همه', ...cities], g.city ?? 'همه', (x) => g.city = x == 'همه' ? null : x),
                  if (regions.isNotEmpty)
                    group('منطقه / محله', ['همه', ...regions], g.region ?? 'همه', (x) => g.region = x == 'همه' ? null : x),
                  range('قیمت / رهن', 'pMin', 'pMax', 'تومان'),
                  range('متراژ', 'aMin', 'aMax', 'متر'),
                  group('تعداد خواب', ['همه', '1', '2', '3', '4+'],
                      g.beds == 0 ? 'همه' : (g.beds >= 4 ? '4+' : '${g.beds}'),
                      (x) => g.beds = x == 'همه' ? 0 : (x == '4+' ? 4 : int.parse(x))),
                  range('طبقه', 'fMin', 'fMax', 'طبقه'),
                  sw('پارکینگ', g.parking, (x) => g.parking = x),
                  sw('انباری', g.storage, (x) => g.storage = x),
                  sw('آسانسور', g.elevator, (x) => g.elevator = x),
                  sw('فقط دارای عکس یا فیلم', g.withMedia, (x) => g.withMedia = x),
                  sw('فقط علاقه‌مندی‌ها', g.onlyFav, (x) => g.onlyFav = x),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: red),
                    onPressed: () {
                      g.pMin = num_(cs['pMin']!.text);
                      g.pMax = num_(cs['pMax']!.text);
                      g.aMin = num_(cs['aMin']!.text);
                      g.aMax = num_(cs['aMax']!.text);
                      g.fMin = num_(cs['fMin']!.text);
                      g.fMax = num_(cs['fMax']!.text);
                      Navigator.pop(ctx, g);
                    },
                    child: const Text('اعمال فیلتر', style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ]),
          ),
        );
      }),
    );
    if (res != null) setState(() => f = res);
  }

  Widget card(Rec r) {
    final off = ['فروخته شد', 'اجاره رفت', 'لغو'].contains(v(r, 'status'));
    final ph = v(r, 'ownerPhone');
    final fav = r['fav'] == 1;
    final mc = mediaOf(r).length;
    return GestureDetector(
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => Detail(r['id'] as int)));
        load();
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
        decoration: cardBox(),
        clipBehavior: Clip.antiAlias,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Stack(children: [
            cover(r),
            Positioned(top: 10, right: 10, child: tag(v(r, 'type'), red)),
            if (off) Positioned(top: 10, right: 90, child: tag(v(r, 'status'), Colors.black87)),
            Positioned(
              top: 4,
              left: 4,
              child: IconButton(
                style: IconButton.styleFrom(backgroundColor: Colors.white70),
                icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: red),
                onPressed: () async {
                  await db.update('props', {'fav': fav ? 0 : 1}, where: 'id=?', whereArgs: [r['id']]);
                  load();
                },
              ),
            ),
            if (mc > 0)
              Positioned(
                bottom: 8,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(8)),
                  child: Row(children: [
                    const Icon(Icons.photo_library_outlined, size: 14, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(fa(mc), style: const TextStyle(color: Colors.white, fontSize: 11)),
                  ]),
                ),
              ),
          ]),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titleOf(r), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              if (v(r, 'code').isNotEmpty)
                Text('کد ${fa(v(r, 'code'))}', style: const TextStyle(fontSize: 11, color: Colors.black45)),
              const SizedBox(height: 8),
              Wrap(runSpacing: 4, children: specs(r)),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                  child: Text(priceText(r),
                      style: const TextStyle(color: red, fontWeight: FontWeight.w800, fontSize: 16)),
                ),
                if (ph.isNotEmpty)
                  IconButton(
                    style: IconButton.styleFrom(backgroundColor: const Color(0xFFE8F6EC)),
                    icon: const Icon(Icons.call, color: Colors.green, size: 20),
                    onPressed: () => dial(ph),
                  ),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final list = shown;
    return Scaffold(
      appBar: AppBar(title: const Text('دفتر املاک', style: TextStyle(fontWeight: FontWeight.w800, color: red))),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: red,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('ملک جدید'),
        onPressed: () async {
          await Navigator.push(context, MaterialPageRoute(builder: (_) => const PropForm()));
          load();
        },
      ),
      body: Column(children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: Row(children: [
            Expanded(
              child: TextField(
                onChanged: (x) => setState(() => q = x.trim()),
                decoration: InputDecoration(
                  hintText: 'جستجو در املاک...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: const Color(0xFFF0F1F3),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Badge(
              isLabelVisible: f.count > 0,
              label: Text(fa(f.count)),
              child: IconButton.filledTonal(icon: const Icon(Icons.tune), onPressed: openFilter),
            ),
          ]),
        ),
        Container(
          color: Colors.white,
          height: 46,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 10), children: [
            for (final t in ['همه', ...types])
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: ChoiceChip(
                  label: Text(t),
                  selected: f.type == t,
                  selectedColor: const Color(0xFFFFE3E7),
                  onSelected: (_) => setState(() => f.type = t),
                ),
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
          child: Align(
              alignment: Alignment.centerRight,
              child: Text('${fa(list.length)} ملک', style: const TextStyle(color: Colors.black54, fontSize: 12))),
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('ملکی پیدا نشد', style: TextStyle(color: Colors.black45)))
              : ListView.builder(padding: const EdgeInsets.only(bottom: 90), itemCount: list.length, itemBuilder: (_, i) => card(list[i])),
        ),
      ]),
    );
  }
}

// ---------- media widgets ----------
class VideoTile extends StatefulWidget {
  final String path;
  const VideoTile(this.path, {super.key});
  @override
  State<VideoTile> createState() => _VideoTileState();
}

class _VideoTileState extends State<VideoTile> {
  late VideoPlayerController c;
  bool ready = false;
  @override
  void initState() {
    super.initState();
    c = VideoPlayerController.file(File(widget.path))
      ..initialize().then((_) {
        if (mounted) setState(() => ready = true);
      });
  }

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        color: Colors.black,
        child: !ready
            ? const Center(child: CircularProgressIndicator(color: Colors.white))
            : GestureDetector(
                onTap: () => setState(() => c.value.isPlaying ? c.pause() : c.play()),
                child: Stack(alignment: Alignment.center, children: [
                  Center(child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c))),
                  ValueListenableBuilder<VideoPlayerValue>(
                    valueListenable: c,
                    builder: (_, val, __) =>
                        val.isPlaying ? const SizedBox() : const Icon(Icons.play_circle_fill, size: 64, color: Colors.white70),
                  ),
                ]),
              ),
      );
}

class Gallery extends StatefulWidget {
  final Rec r;
  const Gallery(this.r, {super.key});
  @override
  State<Gallery> createState() => _GalleryState();
}

class _GalleryState extends State<Gallery> {
  int i = 0;
  @override
  Widget build(BuildContext context) {
    final m = mediaOf(widget.r).where((e) => File(e[1]).existsSync()).toList();
    if (m.isEmpty) return cover(widget.r, h: 260);
    return SizedBox(
      height: 280,
      child: Stack(children: [
        PageView.builder(
          itemCount: m.length,
          onPageChanged: (x) => setState(() => i = x),
          itemBuilder: (_, k) => m[k][0] == 'v'
              ? VideoTile(m[k][1])
              : GestureDetector(
                  onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (_) => Scaffold(
                                backgroundColor: Colors.black,
                                appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
                                body: Center(child: InteractiveViewer(child: Image.file(File(m[k][1])))),
                              ))),
                  child: Image.file(File(m[k][1]), fit: BoxFit.cover, width: double.infinity, cacheWidth: 1200),
                ),
        ),
        Positioned(
          bottom: 10,
          left: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(10)),
            child: Text('${fa(i + 1)} / ${fa(m.length)}', style: const TextStyle(color: Colors.white, fontSize: 12)),
          ),
        ),
      ]),
    );
  }
}

// ---------- detail ----------
class Detail extends StatefulWidget {
  final int id;
  const Detail(this.id, {super.key});
  @override
  State<Detail> createState() => _DetailState();
}

class _DetailState extends State<Detail> {
  Rec? r;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final x = await db.query('props', where: 'id=?', whereArgs: [widget.id]);
    if (mounted) setState(() => r = x.isEmpty ? null : x.first);
  }

  Widget info(String k, String val) => val.isEmpty
      ? const SizedBox()
      : Container(
          width: (MediaQuery.of(context).size.width - 56) / 2,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFF5F6F8), borderRadius: BorderRadius.circular(12)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(k, style: const TextStyle(fontSize: 11, color: Colors.black45)),
            const SizedBox(height: 2),
            Text(val, style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
        );

  Widget sec(String t, Widget child) => Container(
        margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
        padding: const EdgeInsets.all(14),
        decoration: cardBox(),
        width: double.infinity,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
          const SizedBox(height: 10),
          child,
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final x = r;
    if (x == null) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final ph = v(x, 'ownerPhone');
    final map = v(x, 'mapUrl');
    final fav = x['fav'] == 1;
    Widget fac(String k, String t) => v(x, k) == '1'
        ? Chip(avatar: const Icon(Icons.check_circle, color: Colors.green, size: 18), label: Text(t))
        : const SizedBox();
    return Scaffold(
      appBar: AppBar(
        title: Text(titleOf(x), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        actions: [
          IconButton(
            icon: Icon(fav ? Icons.favorite : Icons.favorite_border, color: red),
            onPressed: () async {
              await db.update('props', {'fav': fav ? 0 : 1}, where: 'id=?', whereArgs: [widget.id]);
              load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () async {
              await Navigator.push(context, MaterialPageRoute(builder: (_) => PropForm(row: x)));
              load();
            },
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('این ملک حذف شود؟'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('خیر')),
                    TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('بله')),
                  ],
                ),
              );
              if (ok == true) {
                await db.delete('props', where: 'id=?', whereArgs: [widget.id]);
                if (mounted) Navigator.pop(context);
              }
            },
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          color: Colors.white,
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: red, minimumSize: const Size(0, 48)),
                onPressed: ph.isEmpty ? null : () => dial(ph),
                icon: const Icon(Icons.call),
                label: const Text('تماس با مالک'),
              ),
            ),
            if (map.isNotEmpty) ...[
              const SizedBox(width: 10),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => launchUrl(Uri.parse(map.startsWith('http') ? map : 'https://$map'),
                    mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.location_on_outlined),
                label: const Text('نقشه'),
              ),
            ],
          ]),
        ),
      ),
      body: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
        Gallery(x),
        sec(
            v(x, 'type'),
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(priceText(x), style: const TextStyle(color: red, fontWeight: FontWeight.w800, fontSize: 20)),
              if (v(x, 'code').isNotEmpty) Text('کد ملک: ${fa(v(x, 'code'))}', style: const TextStyle(color: Colors.black45)),
              const SizedBox(height: 4),
              tag(v(x, 'status'), v(x, 'status') == 'فعال' ? Colors.green : Colors.black87),
            ])),
        sec(
            'مشخصات',
            Wrap(spacing: 8, runSpacing: 8, children: [
              info('متراژ', v(x, 'area').isEmpty ? '' : '${fa(v(x, 'area'))} متر'),
              info('تعداد خواب', fa(v(x, 'beds'))),
              info('سرویس بهداشتی', fa(v(x, 'baths'))),
              info('طبقه', fa(v(x, 'floor'))),
              info('تعداد کل طبقات', fa(v(x, 'floors'))),
              info('سن بنا', v(x, 'age').isEmpty ? '' : '${fa(v(x, 'age'))} سال'),
              info('نوع سند', v(x, 'docType')),
              info('شهر', v(x, 'city')),
              info('منطقه', v(x, 'region')),
            ])),
        if ([v(x, 'parking'), v(x, 'storage'), v(x, 'elevator')].contains('1'))
          sec('امکانات', Wrap(spacing: 8, children: [fac('parking', 'پارکینگ'), fac('storage', 'انباری'), fac('elevator', 'آسانسور')])),
        if (v(x, 'address').isNotEmpty) sec('آدرس', Text(v(x, 'address'))),
        sec(
            'مالک',
            Row(children: [
              const CircleAvatar(backgroundColor: Color(0xFFFFE3E7), child: Icon(Icons.person, color: red)),
              const SizedBox(width: 10),
              Expanded(child: Text('${v(x, 'owner')}\n${fa(ph)}')),
            ])),
        if (v(x, 'notes').isNotEmpty) sec('یادداشت', Text(v(x, 'notes'))),
      ]),
    );
  }
}

// ---------- property form ----------
class PropForm extends StatefulWidget {
  final Rec? row;
  const PropForm({super.key, this.row});
  @override
  State<PropForm> createState() => _PropFormState();
}

class _PropFormState extends State<PropForm> {
  static const tk = [
    'code', 'city', 'region', 'address', 'mapUrl', 'area', 'beds', 'baths', 'floor', 'floors', 'age',
    'price', 'rent', 'owner', 'ownerPhone', 'notes'
  ];
  late final Map<String, TextEditingController> c;
  String type = types.first, status = statuses.first, doc = docs.last;
  bool parking = false, storage = false, elevator = false;
  List<String> media = [];

  @override
  void initState() {
    super.initState();
    final r = widget.row;
    c = {for (final k in tk) k: TextEditingController(text: r == null ? '' : v(r, k))};
    if (r != null) {
      if (types.contains(v(r, 'type'))) type = v(r, 'type');
      if (statuses.contains(v(r, 'status'))) status = v(r, 'status');
      if (docs.contains(v(r, 'docType'))) doc = v(r, 'docType');
      parking = v(r, 'parking') == '1';
      storage = v(r, 'storage') == '1';
      elevator = v(r, 'elevator') == '1';
      media = v(r, 'media').split('\n').where((e) => e.length > 2).toList();
    }
  }

  Future<String> keep(String src) async {
    final d = await getApplicationDocumentsDirectory();
    final dest = p.join(d.path, '${DateTime.now().microsecondsSinceEpoch}_${p.basename(src)}');
    await File(src).copy(dest);
    return dest;
  }

  Future<void> addImgs() async {
    final xs = await ImagePicker().pickMultiImage(imageQuality: 85);
    for (final x in xs) {
      media.add('i|${await keep(x.path)}');
    }
    if (mounted) setState(() {});
  }

  Future<void> addVid() async {
    final x = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (x != null) media.add('v|${await keep(x.path)}');
    if (mounted) setState(() {});
  }

  Widget tf(String k, String label, {bool nm = false, int lines = 1, bool money = false}) {
    final n = money ? num_(c[k]!.text) : null;
    return TextField(
      controller: c[k],
      maxLines: lines,
      keyboardType: nm ? TextInputType.number : null,
      onChanged: money ? (_) => setState(() {}) : null,
      decoration: InputDecoration(
        labelText: label,
        helperText: n == null ? null : '${short(n)} تومان',
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  Widget row2(Widget a, Widget b) =>
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [Expanded(child: a), const SizedBox(width: 10), Expanded(child: b)]);
  Widget gap(Widget w) => Padding(padding: const EdgeInsets.only(bottom: 12), child: w);
  Widget head(String t) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 10),
      child: Text(t, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: red)));

  Widget dd(String label, String val, List<String> opts, void Function(String) on) => DropdownButtonFormField<String>(
        value: val,
        decoration: InputDecoration(
            labelText: label, filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
        items: [for (final o in opts) DropdownMenuItem(value: o, child: Text(o))],
        onChanged: (x) => setState(() => on(x!)),
      );

  Future<void> save() async {
    final data = <String, Object?>{
      for (final k in tk) k: c[k]!.text.trim(),
      'type': type,
      'status': status,
      'docType': doc,
      'parking': parking ? '1' : '0',
      'storage': storage ? '1' : '0',
      'elevator': elevator ? '1' : '0',
      'media': media.join('\n'),
    };
    final r = widget.row;
    if (r == null) {
      await db.insert('props', data);
    } else {
      await db.update('props', data, where: 'id=?', whereArgs: [r['id']]);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(widget.row == null ? 'ملک جدید' : 'ویرایش ملک')),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: red, minimumSize: const Size(double.infinity, 50)),
              onPressed: save,
              child: const Text('ذخیره', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            ),
          ),
        ),
        body: ListView(padding: const EdgeInsets.all(14), children: [
          head('عکس و فیلم'),
          SizedBox(
            height: 96,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (var i = 0; i < media.length; i++)
                Container(
                  width: 96,
                  margin: const EdgeInsetsDirectional.only(end: 8),
                  decoration: BoxDecoration(color: Colors.black12, borderRadius: BorderRadius.circular(12)),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(fit: StackFit.expand, children: [
                    media[i].startsWith('i')
                        ? Image.file(File(media[i].substring(2)), fit: BoxFit.cover, cacheWidth: 300)
                        : const Center(child: Icon(Icons.videocam, size: 36)),
                    Positioned(
                      top: 2,
                      right: 2,
                      child: InkWell(
                        onTap: () => setState(() => media.removeAt(i)),
                        child: const CircleAvatar(radius: 11, backgroundColor: Colors.black54, child: Icon(Icons.close, size: 14, color: Colors.white)),
                      ),
                    ),
                  ]),
                ),
              for (final b in [
                [Icons.add_photo_alternate_outlined, 'عکس', addImgs],
                [Icons.video_call_outlined, 'فیلم', addVid]
              ])
                InkWell(
                  onTap: b[2] as VoidCallback,
                  child: Container(
                    width: 96,
                    margin: const EdgeInsetsDirectional.only(end: 8),
                    decoration: BoxDecoration(color: const Color(0xFFFFE3E7), borderRadius: BorderRadius.circular(12)),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Icon(b[0] as IconData, color: red, size: 30),
                      Text(b[1] as String, style: const TextStyle(color: red)),
                    ]),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          head('اطلاعات اصلی'),
          gap(row2(tf('code', 'کد ملک'), dd('نوع معامله', type, types, (x) => type = x))),
          gap(dd('وضعیت', status, statuses, (x) => status = x)),
          gap(row2(tf('city', 'شهر'), tf('region', 'منطقه / محله'))),
          gap(tf('address', 'آدرس', lines: 2)),
          gap(tf('mapUrl', 'لینک لوکیشن (نشان، بلد، گوگل مپ)')),
          head('مشخصات'),
          gap(row2(tf('area', 'متراژ', nm: true), tf('age', 'سن بنا', nm: true))),
          gap(row2(tf('beds', 'تعداد خواب', nm: true), tf('baths', 'سرویس بهداشتی', nm: true))),
          gap(row2(tf('floor', 'طبقه', nm: true), tf('floors', 'کل طبقات', nm: true))),
          gap(dd('نوع سند', doc, docs, (x) => doc = x)),
          head('قیمت'),
          gap(tf('price', type == 'فروش' ? 'قیمت کل (تومان)' : 'مبلغ رهن / ودیعه (تومان)', nm: true, money: true)),
          if (type != 'فروش') gap(tf('rent', 'اجارهٔ ماهانه (تومان)', nm: true, money: true)),
          head('امکانات'),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('پارکینگ'), value: parking, onChanged: (x) => setState(() => parking = x)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('انباری'), value: storage, onChanged: (x) => setState(() => storage = x)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('آسانسور'), value: elevator, onChanged: (x) => setState(() => elevator = x)),
          head('مالک'),
          gap(row2(tf('owner', 'نام مالک'), tf('ownerPhone', 'شماره مالک', nm: true))),
          head('یادداشت'),
          gap(tf('notes', 'یادداشت', lines: 3)),
        ]),
      );
}

// ---------- clients ----------
class ClientsPage extends StatefulWidget {
  const ClientsPage({super.key});
  @override
  State<ClientsPage> createState() => _ClientsPageState();
}

class _ClientsPageState extends State<ClientsPage> {
  List<Rec> rows = [];
  String q = '';
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await db.query('clients', orderBy: 'id DESC');
    if (mounted) setState(() => rows = r);
  }

  Future<void> edit([Rec? row]) async {
    const labels = {'name': 'نام مشتری', 'phone': 'شماره تماس', 'need': 'نیاز مشتری', 'budget': 'بودجه (تومان)', 'notes': 'یادداشت'};
    final c = {for (final k in cCols) k: TextEditingController(text: row == null ? '' : v(row, k))};
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            for (final k in cCols)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: TextField(
                  controller: c[k],
                  maxLines: (k == 'need' || k == 'notes') ? 3 : 1,
                  keyboardType: k == 'phone' ? TextInputType.phone : null,
                  decoration: InputDecoration(labelText: labels[k], border: OutlineInputBorder(borderRadius: BorderRadius.circular(12))),
                ),
              ),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: red),
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('ذخیره')),
            ),
          ]),
        ),
      ),
    );
    if (ok != true) return;
    final data = <String, Object?>{for (final k in cCols) k: c[k]!.text.trim()};
    if (row == null) {
      await db.insert('clients', data);
    } else {
      await db.update('clients', data, where: 'id=?', whereArgs: [row['id']]);
    }
    load();
  }

  Future<void> remove(Rec r) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف شود؟'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('خیر')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('بله')),
        ],
      ),
    );
    if (ok == true) {
      await db.delete('clients', where: 'id=?', whereArgs: [r['id']]);
      load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = rows.where((r) => q.isEmpty || cCols.any((k) => v(r, k).contains(q))).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('مشتری‌ها', style: TextStyle(fontWeight: FontWeight.w800))),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: red,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('مشتری جدید'),
        onPressed: () => edit(),
      ),
      body: Column(children: [
        Container(
          color: Colors.white,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: TextField(
            onChanged: (x) => setState(() => q = x.trim()),
            decoration: InputDecoration(
              hintText: 'جستجوی مشتری...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: const Color(0xFFF0F1F3),
              isDense: true,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: list.isEmpty
              ? const Center(child: Text('مشتری‌ای ثبت نشده', style: TextStyle(color: Colors.black45)))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
                  itemCount: list.length,
                  itemBuilder: (_, i) {
                    final r = list[i];
                    final name = v(r, 'name');
                    final b = num_(r['budget']);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      decoration: cardBox(),
                      child: ListTile(
                        onTap: () => edit(r),
                        leading: CircleAvatar(
                            backgroundColor: const Color(0xFFFFE3E7),
                            child: Text(name.isEmpty ? '?' : name[0], style: const TextStyle(color: red, fontWeight: FontWeight.w800))),
                        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text('${fa(v(r, 'phone'))}${b == null ? '' : ' • بودجه ${short(b)}'}\n${v(r, 'need')}', maxLines: 3),
                        isThreeLine: true,
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (v(r, 'phone').isNotEmpty)
                            IconButton(icon: const Icon(Icons.call, color: Colors.green), onPressed: () => dial(v(r, 'phone'))),
                          IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => remove(r)),
                        ]),
                      ),
                    );
                  }),
        ),
      ]),
    );
  }
}

// ---------- about ----------
class AboutPage extends StatelessWidget {
  const AboutPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: FutureBuilder<List<int>>(
          future: () async {
            final a = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM props')) ?? 0;
            final b = Sqflite.firstIntValue(await db.rawQuery('SELECT COUNT(*) FROM clients')) ?? 0;
            return [a, b];
          }(),
          builder: (_, s) {
            final d = s.data ?? [0, 0];
            return ListView(children: [
              Container(
                padding: const EdgeInsets.fromLTRB(20, 70, 20, 36),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(colors: [Color(0xFFEF394E), Color(0xFFB71C2E)], begin: Alignment.topRight, end: Alignment.bottomLeft),
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
                ),
                child: const Column(children: [
                  CircleAvatar(radius: 38, backgroundColor: Colors.white, child: Icon(Icons.apartment, size: 42, color: red)),
                  SizedBox(height: 14),
                  Text('دفتر املاک', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                  SizedBox(height: 4),
                  Text('نسخه ۲٫۰', style: TextStyle(color: Colors.white70)),
                ]),
              ),
              Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.all(16),
                decoration: cardBox(),
                child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                  Column(children: [
                    Text(fa(d[0]), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: red)),
                    const Text('ملک ثبت‌شده'),
                  ]),
                  Column(children: [
                    Text(fa(d[1]), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: red)),
                    const Text('مشتری'),
                  ]),
                ]),
              ),
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                decoration: cardBox(),
                child: const ListTile(
                  leading: Icon(Icons.person_outline, color: red),
                  title: Text('سازنده'),
                  subtitle: Text('محمد عبدالهی', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                ),
              ),
            ]);
          },
        ),
      );
}
