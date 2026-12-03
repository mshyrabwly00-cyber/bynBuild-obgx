import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

const green = Color(0xFF0B5D45);
const cream = Color(0xFFFBF3E0);

/// صورة الدجاجة خلفيةً للصفحات، مع تعتيم خفيف لوضوح النص.
const backdrop = BoxDecoration(
  color: Color(0xFF16463A),
  image: DecorationImage(
    image: AssetImage('assets/splash.jpg'),
    fit: BoxFit.cover,
    colorFilter: ColorFilter.mode(Color(0x59000000), BlendMode.darken),
  ),
);

void toast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

Future<void> call(BuildContext context, String phone) async {
  var ok = false;
  try {
    ok = await launchUrl(
        Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'[^0-9+*#]'), '')));
  } catch (_) {
    ok = false;
  }
  if (!ok && context.mounted) toast(context, 'تعذر فتح تطبيق الاتصال');
}

Future<bool> confirm(BuildContext context, String message) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('إلغاء')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('تأكيد')),
        ],
      ),
    ) ??
    false;

/// يوسّط المحتوى ويحدد عرضه على الشاشات الكبيرة.
class Centered extends StatelessWidget {
  const Centered({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints.expand(),
        decoration: backdrop,
        child: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 800), child: child),
          ),
        ),
      );
}

class Field {
  const Field(this.key, this.label,
      {this.type = TextInputType.text, this.required = false});
  final String key;
  final String label;
  final TextInputType type;
  final bool required;
}

class FormDialog extends StatefulWidget {
  const FormDialog(
      {super.key,
      required this.title,
      required this.fields,
      this.initial = const {}});
  final String title;
  final List<Field> fields;
  final Map<String, String> initial;

  @override
  State<FormDialog> createState() => _FormDialogState();
}

class _FormDialogState extends State<FormDialog> {
  final _form = GlobalKey<FormState>();
  late final Map<String, TextEditingController> _inputs = {
    for (final f in widget.fields)
      f.key: TextEditingController(text: widget.initial[f.key] ?? ''),
  };

  @override
  void dispose() {
    for (final c in _inputs.values) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        scrollable: true,
        content: SizedBox(
          width: 420,
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final f in widget.fields)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextFormField(
                      controller: _inputs[f.key],
                      keyboardType: f.type,
                      maxLines: f.type == TextInputType.multiline ? 4 : 1,
                      decoration: InputDecoration(labelText: f.label),
                      validator: (v) => f.required && (v ?? '').trim().isEmpty
                          ? 'هذا الحقل مطلوب'
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلغاء')),
          FilledButton(
            onPressed: () {
              if (!_form.currentState!.validate()) return;
              Navigator.pop(context, <String, String>{
                for (final e in _inputs.entries) e.key: e.value.text.trim(),
              });
            },
            child: const Text('حفظ'),
          ),
        ],
      );
}
