import 'package:flutter/material.dart';

import 'store.dart';
import 'widgets.dart';

class Section {
  const Section(this.key, this.title, this.subtitle, this.icon, this.fields);
  final String key;
  final String title;
  final String subtitle;
  final IconData icon;
  final List<Field> fields;
}

const _phone = Field('phone', 'رقم الهاتف', type: TextInputType.phone);

const engineers = Section('engineers', 'أسماء المهندسين',
    'الأسماء، الهواتف، ومواقع العمل', Icons.engineering, [
  Field('name', 'اسم المهندس', required: true),
  _phone,
  Field('site', 'موقع العمل'),
]);

const workers = Section('workers', 'أسماء العمال',
    'بيانات عمال مزارع الأمهات', Icons.badge, [
  Field('name', 'الاسم', required: true),
  Field('nationality', 'الجنسية'),
  Field('permit', 'التصريح'),
  Field('status', 'الحالة'),
  Field('salary', 'الراتب', type: TextInputType.number),
  Field('year', 'سنة العمل', type: TextInputType.number),
  Field('site', 'مكان العمل'),
]);

const admins = Section('admins', 'أرقام الإدارة',
    'المدراء، الموارد البشرية، دكتور العيادة', Icons.contact_phone, [
  Field('name', 'الاسم', required: true),
  Field('role', 'الوظيفة'),
  _phone,
]);

const notes = Section(
    'notes', 'الملاحظات', 'ملاحظات العمل', Icons.sticky_note_2, [
  Field('name', 'العنوان', required: true),
  Field('text', 'نص الملاحظة', type: TextInputType.multiline),
]);

const farmFields = [
  Field('name', 'اسم المزرعة', required: true),
  Field('location', 'الموقع'),
  Field('engineer', 'المهندس المسؤول'),
  _phone,
  Field('birds', 'عدد الطيور', type: TextInputType.number),
  Field('details', 'تفاصيل إضافية', type: TextInputType.multiline),
];

Future<void> _send(BuildContext context, Future<void> Function() action) async {
  toast(context, 'جارٍ الحفظ...');
  try {
    await action();
    if (context.mounted) toast(context, 'تم الحفظ');
  } catch (e) {
    if (context.mounted) toast(context, errorText(e));
  }
}

/// تفاصيل سجل واحد: القيم المعبأة فقط.
List<Widget> _details(List<Field> fields, Item record) => [
      for (final f in fields.skip(1))
        if ((record[f.key] ?? '').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text('${f.label}: '
                '${f.key == 'phone' ? '\u2066${record[f.key]}\u2069' : record[f.key]}'),
          ),
    ];

class ListPage extends StatefulWidget {
  const ListPage({super.key, required this.section});
  final Section section;

  @override
  State<ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<ListPage> {
  String _query = '';

  List<Item> get _items => store.data[widget.section.key] ?? [];

  Future<void> _edit([Item? item]) async {
    final result = await showDialog<Item>(
      context: context,
      builder: (_) => FormDialog(
        title: item == null ? 'إضافة' : 'تعديل',
        fields: widget.section.fields,
        initial: item ?? const {},
      ),
    );
    if (result == null || !mounted) return;
    await _send(
        context, () => store.put(widget.section.key, item?['id'], result));
  }

  Future<void> _delete(Item item) async {
    if (!await confirm(context, 'حذف "${item['name']}"؟') || !mounted) return;
    await _send(context, () => store.remove(widget.section.key, item['id']!));
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: store, builder: _page);

  Widget _page(BuildContext context, Widget? _) {
    final admin = store.isAdmin;
    final q = _query.trim().toLowerCase();
    final shown = _items
        .where((r) =>
            q.isEmpty ||
            r.entries.any(
                (e) => e.key != 'id' && e.value.toLowerCase().contains(q)))
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(widget.section.title)),
      floatingActionButton: admin
          ? FloatingActionButton.extended(
              onPressed: _edit,
              icon: const Icon(Icons.add),
              label: const Text('إضافة'))
          : null,
      body: Centered(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search), hintText: 'بحث...'),
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? Center(
                    child: Chip(
                        label: Text(_items.isEmpty
                            ? 'لا توجد بيانات بعد'
                            : 'لا توجد نتائج')))
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 90),
                    itemCount: shown.length,
                    itemBuilder: (_, i) {
                      final r = shown[i];
                      final phone = r['phone'] ?? '';
                      return Card(
                        child: ListTile(
                          leading: CircleAvatar(child: Text('${i + 1}')),
                          title: Text(r['name'] ?? '',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold)),
                          subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: _details(widget.section.fields, r)),
                          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                            if (phone.isNotEmpty)
                              IconButton(
                                  tooltip: 'اتصال',
                                  icon: const Icon(Icons.call, color: green),
                                  onPressed: () => call(context, phone)),
                            if (admin)
                              PopupMenuButton<String>(
                                onSelected: (v) =>
                                    v == 'edit' ? _edit(r) : _delete(r),
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                      value: 'edit', child: Text('تعديل')),
                                  PopupMenuItem(
                                      value: 'delete', child: Text('حذف')),
                                ],
                              ),
                          ]),
                        ),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}

class FarmsPage extends StatelessWidget {
  const FarmsPage({super.key});

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: store, builder: _page);

  Widget _page(BuildContext context, Widget? _) {
    final farms = store.data['farms'] ?? [];
    return Scaffold(
      appBar: AppBar(title: Text('مزارع الأمهات (${farms.length} مزرعة)')),
      body: Centered(
        child: GridView.builder(
          padding: const EdgeInsets.all(12),
          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 200,
              mainAxisExtent: 130,
              crossAxisSpacing: 8,
              mainAxisSpacing: 8),
          itemCount: farms.length,
          itemBuilder: (_, i) => Card(
            color: const Color(0xFFE3F1E8),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => FarmPage(farms[i]['id']!))),
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.warehouse, color: green, size: 34),
                      const SizedBox(height: 6),
                      Text(farms[i]['name'] ?? '',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                    ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class FarmPage extends StatelessWidget {
  const FarmPage(this.id, {super.key});
  final String id;

  Future<void> _edit(BuildContext context, Item farm) async {
    final result = await showDialog<Item>(
      context: context,
      builder: (_) => FormDialog(
          title: 'تعديل المزرعة', fields: farmFields, initial: farm),
    );
    if (result == null || !context.mounted) return;
    await _send(context, () => store.saveFarm(farm, result));
  }

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: store, builder: _page);

  Widget _page(BuildContext context, Widget? _) {
    final farm = (store.data['farms'] ?? []).firstWhere((f) => f['id'] == id,
        orElse: () => <String, String>{});
    final phone = farm['phone'] ?? '';
    final staff = (store.data['workers'] ?? [])
        .where((w) => w['site'] == farm['name'])
        .toList();
    final info = _details(farmFields, farm);

    return Scaffold(
      appBar: AppBar(title: Text(farm['name'] ?? ''), actions: [
        if (store.isAdmin)
          IconButton(
              tooltip: 'تعديل',
              onPressed: () => _edit(context, farm),
              icon: const Icon(Icons.edit)),
      ]),
      body: Centered(
        child: ListView(padding: const EdgeInsets.all(12), children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (info.isEmpty) const Text('لا توجد تفاصيل بعد'),
                  ...info,
                  if (phone.isNotEmpty)
                    TextButton.icon(
                        onPressed: () => call(context, phone),
                        icon: const Icon(Icons.call),
                        label: const Text('اتصال')),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text('عمال المزرعة (${staff.length})',
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(color: Colors.white)),
          ),
          if (staff.isEmpty)
            const Padding(
              padding: EdgeInsets.all(8),
              child: Text(
                  'يظهر هنا كل عامل "مكان عمله" مطابق لاسم هذه المزرعة.',
                  style: TextStyle(color: Colors.white)),
            ),
          for (final w in staff)
            Card(
              child: ListTile(
                leading: const Icon(Icons.person),
                title: Text(w['name'] ?? ''),
                subtitle: Text(w['status'] ?? ''),
              ),
            ),
        ]),
      ),
    );
  }
}
