import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:url_launcher/url_launcher.dart';

late Database db;
typedef Rec = Map<String, Object?>;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  db = await openDatabase(
    p.join(await getDatabasesPath(), 'estate.db'),
    version: 1,
    onCreate: (d, v) async {
      await d.execute(
          'CREATE TABLE props(id INTEGER PRIMARY KEY AUTOINCREMENT, code TEXT, type TEXT, region TEXT, address TEXT, area TEXT, price TEXT, owner TEXT, ownerPhone TEXT, status TEXT, notes TEXT)');
      await d.execute(
          'CREATE TABLE clients(id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT, phone TEXT, need TEXT, budget TEXT, notes TEXT)');
    },
  );
  runApp(const App());
}

class F {
  final String k, l;
  final List<String>? opts;
  final bool multi, num;
  const F(this.k, this.l, {this.opts, this.multi = false, this.num = false});
}

class Spec {
  final String table;
  final List<F> fields;
  final String Function(Rec) title, sub;
  final String? phone, region;
  Spec(this.table, this.fields, this.title, this.sub, {this.phone, this.region});
}

String v(Rec r, String k) => (r[k] ?? '').toString();

final propSpec = Spec(
  'props',
  const [
    F('code', 'کد ملک'),
    F('type', 'نوع', opts: ['فروش', 'رهن و اجاره', 'اجاره']),
    F('region', 'دسته‌بندی منطقه'),
    F('address', 'آدرس', multi: true),
    F('area', 'متراژ', num: true),
    F('price', 'قیمت'),
    F('owner', 'نام مالک'),
    F('ownerPhone', 'شماره مالک', num: true),
    F('status', 'وضعیت', opts: ['فعال', 'فروخته شد', 'اجاره رفت', 'لغو']),
    F('notes', 'یادداشت', multi: true),
  ],
  (r) => '${v(r, 'code')} • ${v(r, 'type')}',
  (r) => '${v(r, 'region')} • ${v(r, 'area')} متر • ${v(r, 'price')}\nمالک: ${v(r, 'owner')} ${v(r, 'ownerPhone')} • ${v(r, 'status')}',
  phone: 'ownerPhone',
  region: 'region',
);

final clientSpec = Spec(
  'clients',
  const [
    F('name', 'نام مشتری'),
    F('phone', 'شماره تماس', num: true),
    F('need', 'نیاز مشتری', multi: true),
    F('budget', 'بودجه'),
    F('notes', 'یادداشت', multi: true),
  ],
  (r) => v(r, 'name'),
  (r) => '${v(r, 'phone')} • ${v(r, 'budget')}\n${v(r, 'need')}',
  phone: 'phone',
);

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'دفتر املاک',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
        builder: (c, w) => Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const Home(),
      );
}

class Home extends StatelessWidget {
  const Home({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 2,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('دفتر املاک'),
            actions: [
              IconButton(
                icon: const Icon(Icons.info_outline),
                onPressed: () => showDialog(
                  context: context,
                  builder: (_) => AlertDialog(
                    title: const Text('درباره برنامه'),
                    content: const Text('دفتر املاک\nنسخه ۱.۰\n\nسازنده: محمد عبدالهی'),
                    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('بستن'))],
                  ),
                ),
              ),
            ],
            bottom: const TabBar(tabs: [Tab(text: 'فایل‌های ملک'), Tab(text: 'مشتری‌ها')]),
          ),
          body: TabBarView(children: [ListTab(propSpec), ListTab(clientSpec)]),
        ),
      );
}

class ListTab extends StatefulWidget {
  final Spec s;
  const ListTab(this.s, {super.key});
  @override
  State<ListTab> createState() => _ListTabState();
}

class _ListTabState extends State<ListTab> {
  List<Rec> rows = [];
  String q = '';
  String? reg;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final r = await db.query(widget.s.table, orderBy: 'id DESC');
    if (mounted) setState(() => rows = r);
  }

  Future<void> edit([Rec? row]) async {
    final s = widget.s;
    final c = <String, TextEditingController>{
      for (final f in s.fields) f.k: TextEditingController(text: row == null ? '' : v(row, f.k))
    };
    final sel = <String, String>{
      for (final f in s.fields.where((f) => f.opts != null))
        f.k: (row != null && f.opts!.contains(v(row, f.k))) ? v(row, f.k) : f.opts!.first
    };
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(ctx).viewInsets.bottom + 16),
        child: StatefulBuilder(
          builder: (ctx, set) => SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              for (final f in s.fields)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: f.opts != null
                      ? DropdownButtonFormField<String>(
                          value: sel[f.k],
                          decoration: InputDecoration(labelText: f.l, border: const OutlineInputBorder()),
                          items: [for (final o in f.opts!) DropdownMenuItem(value: o, child: Text(o))],
                          onChanged: (x) => set(() => sel[f.k] = x!),
                        )
                      : TextField(
                          controller: c[f.k],
                          maxLines: f.multi ? 3 : 1,
                          keyboardType: f.num ? TextInputType.phone : null,
                          decoration: InputDecoration(labelText: f.l, border: const OutlineInputBorder()),
                        ),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ذخیره')),
              ),
            ]),
          ),
        ),
      ),
    );
    if (ok != true) return;
    final data = <String, Object?>{
      for (final f in s.fields) f.k: f.opts != null ? sel[f.k] : c[f.k]!.text.trim()
    };
    if (row == null) {
      await db.insert(s.table, data);
    } else {
      await db.update(s.table, data, where: 'id=?', whereArgs: [row['id']]);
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
      await db.delete(widget.s.table, where: 'id=?', whereArgs: [r['id']]);
      load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final regions = s.region == null
        ? <String>[]
        : (rows.map((r) => v(r, s.region!)).where((e) => e.isNotEmpty).toSet().toList()..sort());
    final shown = rows.where((r) {
      if (reg != null && v(r, s.region!) != reg) return false;
      if (q.isEmpty) return true;
      return s.fields.any((f) => v(r, f.k).contains(q));
    }).toList();
    return Scaffold(
      floatingActionButton: FloatingActionButton(onPressed: () => edit(), child: const Icon(Icons.add)),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.all(10),
          child: TextField(
            onChanged: (x) => setState(() => q = x.trim()),
            decoration: const InputDecoration(
                hintText: 'جستجو...', prefixIcon: Icon(Icons.search), border: OutlineInputBorder()),
          ),
        ),
        if (regions.isNotEmpty)
          SizedBox(
            height: 44,
            child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 8), children: [
              for (final g in regions)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: FilterChip(
                    label: Text(g),
                    selected: reg == g,
                    onSelected: (x) => setState(() => reg = x ? g : null),
                  ),
                ),
            ]),
          ),
        Expanded(
          child: shown.isEmpty
              ? const Center(child: Text('موردی نیست'))
              : ListView.builder(
                  itemCount: shown.length,
                  itemBuilder: (_, i) {
                    final r = shown[i];
                    final ph = s.phone == null ? '' : v(r, s.phone!);
                    return Card(
                      margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      child: ListTile(
                        title: Text(s.title(r)),
                        subtitle: Text(s.sub(r)),
                        isThreeLine: true,
                        onTap: () => edit(r),
                        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                          if (ph.isNotEmpty)
                            IconButton(
                                icon: const Icon(Icons.call, color: Colors.green),
                                onPressed: () => launchUrl(Uri.parse('tel:$ph'))),
                          IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => remove(r)),
                        ]),
                      ),
                    );
                  },
                ),
        ),
      ]),
    );
  }
}
