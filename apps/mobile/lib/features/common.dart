import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import 'category_chips.dart';
import 'data.dart';
import '../core/i18n.dart';

final pageProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, String>(
      (ref, path) => ref.watch(apiProvider).get(path),
    );

List<Map<String, dynamic>> rows(Object? value) =>
    ((value as List?) ?? const []).cast<Map<String, dynamic>>();

String isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Loading, error, empty-safe refresh around one GET endpoint.
class ApiPage extends ConsumerWidget {
  const ApiPage({
    super.key,
    required this.title,
    required this.path,
    required this.builder,
    this.onAdd,
    this.addLabel,
    this.addFor,
    this.refreshAlso = const [],
  });

  /// Other GET paths shown on this page, reloaded by pull to refresh.
  final List<String> refreshAlso;
  final String title;
  final String path;
  final List<Widget> Function(BuildContext, WidgetRef, Map<String, dynamic>)
  builder;
  final void Function(BuildContext, WidgetRef, Map<String, dynamic>)? onAdd;
  final String? addLabel;

  /// Used instead of [onAdd] and [addLabel] when the button depends on the
  /// data; null hides the button.
  final ({String label, VoidCallback onPressed})? Function(
    BuildContext,
    WidgetRef,
    Map<String, dynamic>,
  )?
  addFor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(pageProvider(path));
    final add = !data.hasValue
        ? null
        : addFor != null
        ? addFor!(context, ref, data.requireValue)
        : onAdd == null
        ? null
        : (
            label: addLabel ?? t('Ekle'),
            onPressed: () => onAdd!(context, ref, data.requireValue),
          );
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      floatingActionButton: add != null
          ? FloatingActionButton.extended(
              backgroundColor: brand,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: Text(add.label),
              onPressed: add.onPressed,
            )
          : null,
      body: RefreshIndicator(
        onRefresh: () {
          for (final other in refreshAlso) {
            ref.invalidate(pageProvider(other));
          }
          return ref.refresh(pageProvider(path).future);
        },
        child: data.when(
          skipLoadingOnRefresh: true,
          loading: () => const LoadingList(),
          error: (e, _) => ErrorRetry(
            message: '$e',
            onRetry: () => ref.invalidate(pageProvider(path)),
          ),
          data: (d) => ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
            children: builder(context, ref, d),
          ),
        ),
      ),
    );
  }
}

class EmptyNote extends StatelessWidget {
  const EmptyNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(28),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: context.muted),
      ),
    ),
  );
}

class Gap extends StatelessWidget {
  const Gap({super.key});

  @override
  Widget build(BuildContext context) => const SizedBox(height: 12);
}

class ProgressCard extends StatelessWidget {
  const ProgressCard({
    super.key,
    required this.title,
    required this.detail,
    required this.value,
    this.actions = const [],
  });

  final String title;
  final String detail;
  final double value;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: context.ink,
                  ),
                ),
              ),
              ...actions,
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8, top: 4, bottom: 8),
            child: LinearProgressIndicator(
              value: value.clamp(0, 1),
              minHeight: 8,
              borderRadius: BorderRadius.circular(8),
              color: value >= 1 ? context.expense : context.accent,
              backgroundColor: context.soft,
            ),
          ),
          Text(detail, style: TextStyle(color: context.muted)),
        ],
      ),
    ),
  );
}

/// Runs a write, refreshes the page and reports failure without a blind retry.
Future<void> runAction(
  BuildContext context,
  WidgetRef ref,
  String refreshPath,
  Future<void> Function(Api api) action,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action(ref.read(apiProvider));
    HapticFeedback.lightImpact();
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text('$e')));
  }
  ref.invalidate(pageProvider(refreshPath));
  ref.invalidate(dashboardProvider);
  ref.invalidate(transactionsProvider);
}

Future<bool> confirmDelete(BuildContext context, String name) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(t('Silinsin mi?')),
        content: Text(
          tx(
            '"$name" silinecek. Bu işlem geri alınamaz.',
            '"$name" will be deleted. This cannot be undone.',
            '„$name“ wird gelöscht. Dies kann nicht rückgängig gemacht werden.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(t('Vazgeç')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(t('Sil'), style: TextStyle(color: context.expense)),
          ),
        ],
      ),
    ) ??
    false;

enum FieldKind { text, amount, choice, category, date }

class FieldSpec {
  const FieldSpec(
    this.key,
    this.label, {
    this.kind = FieldKind.text,
    this.options,
    this.required = true,
    this.initial,
    this.resets,
    this.helper,
    this.allowNegative = false,
    this.fill,
    this.fillLabel,
    this.visible,
  });

  final String key;
  final String label;
  final FieldKind kind;
  final Map<String, String> Function(Map<String, dynamic> values)? options;
  final bool required;
  final Object? initial;

  /// Another field to clear when this one changes.
  final String? resets;

  /// Explanation under the field.
  final String? helper;

  /// Amount fields: an overdrawn account starts below zero.
  final bool allowNegative;

  /// Amount fields: a one-tap value, offered while it is not null.
  final String? Function(Map<String, dynamic> values)? fill;
  final String? fillLabel;

  /// Hidden fields are neither validated nor sent.
  final bool Function(Map<String, dynamic> values)? visible;
}

/// Same text when only letter case (also Turkish ı/i) or spacing differs.
bool sameTyped(String a, String b) {
  String fold(String s) => s
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp('[İIı]'), 'i')
      .toLowerCase();
  return fold(a) == fold(b);
}

Future<void> showFormSheet(
  BuildContext context, {
  required String title,
  required List<FieldSpec> fields,
  required Future<void> Function(Map<String, dynamic> values) onSubmit,
  String? submitLabel,
}) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => _FormSheet(title, fields, onSubmit, submitLabel),
);

class _FormSheet extends StatefulWidget {
  const _FormSheet(this.title, this.fields, this.onSubmit, this.submitLabel);

  final String title;
  final List<FieldSpec> fields;
  final Future<void> Function(Map<String, dynamic>) onSubmit;
  final String? submitLabel;

  @override
  State<_FormSheet> createState() => _FormSheetState();
}

class _FormSheetState extends State<_FormSheet> {
  final _form = GlobalKey<FormState>();
  late final Map<String, dynamic> _values = {
    for (final f in widget.fields)
      if (f.initial != null) f.key: f.initial,
  };
  late final Map<String, TextEditingController> _amounts = {
    for (final f in widget.fields)
      if (f.kind == FieldKind.amount)
        f.key: TextEditingController(text: f.initial?.toString()),
  };
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in _amounts.values) {
      controller.dispose();
    }
    super.dispose();
  }

  bool _shown(FieldSpec f) => f.visible?.call(_values) ?? true;

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    _form.currentState!.save();
    for (final f in widget.fields) {
      if (!_shown(f)) _values.remove(f.key);
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.onSubmit(Map.of(_values));
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context);
    } on ApiException catch (e) {
      if (e.outcomeUnknown) {
        if (mounted) Navigator.pop(context);
        messenger.showSnackBar(SnackBar(content: Text(e.message)));
      } else if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _error = t('Bir sorun oluştu. Lütfen tekrar deneyin.');
          _busy = false;
        });
      }
    }
  }

  Widget _field(FieldSpec f) {
    final decoration = InputDecoration(
      labelText: f.label,
      helperText: f.helper,
      helperMaxLines: 5,
    );
    switch (f.kind) {
      case FieldKind.choice:
        final options = f.options!(_values);
        final current = options.containsKey(_values[f.key])
            ? _values[f.key] as String
            : null;
        return DropdownButtonFormField<String>(
          key: ValueKey('${f.key}-${options.keys.join()}'),
          isExpanded: true,
          initialValue: current,
          decoration: decoration,
          items: [
            for (final o in options.entries)
              DropdownMenuItem(
                value: o.key,
                child: Text(o.value, overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: (v) => setState(() {
            _values[f.key] = v;
            if (f.resets != null) _values.remove(f.resets);
          }),
          validator: (v) => f.required && v == null ? t('Seçin') : null,
        );
      case FieldKind.category:
        final options = f.options!(_values);
        final current = options.containsKey(_values[f.key])
            ? _values[f.key] as String
            : null;
        return CategoryChips(
          key: ValueKey('${f.key}-${options.keys.join()}'),
          options: options,
          value: current,
          required: f.required,
          onChanged: (v) => setState(() => _values[f.key] = v),
        );
      case FieldKind.date:
        final value = _values[f.key] as String?;
        return FormField<String>(
          validator: (_) =>
              f.required && _values[f.key] == null ? t('Tarih seçin') : null,
          builder: (state) => InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: DateTime.tryParse(value ?? '') ?? DateTime.now(),
                firstDate: DateTime(2015),
                lastDate: DateTime(2100),
              );
              if (picked != null) {
                setState(() => _values[f.key] = isoDate(picked));
                state.didChange(isoDate(picked));
              }
            },
            child: InputDecorator(
              decoration: decoration.copyWith(
                errorText: state.errorText,
                // Optional dates can be taken out again.
                suffixIcon: !f.required && _values[f.key] != null
                    ? IconButton(
                        tooltip: tx(
                          'Tarihi kaldır',
                          'Remove date',
                          'Datum entfernen',
                        ),
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          setState(() => _values.remove(f.key));
                          state.didChange(null);
                        },
                      )
                    : const Icon(Icons.calendar_today, size: 18),
              ),
              child: Text(value == null ? t('Seçilmedi') : shortDate(value)),
            ),
          ),
        );
      case FieldKind.amount:
        final fill = f.fill?.call(_values);
        final field = TextFormField(
          controller: _amounts[f.key],
          // Not every numeric keyboard has a minus key.
          keyboardType: f.allowNegative
              ? TextInputType.text
              : const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              RegExp(f.allowNegative ? r'[0-9.,-]' : r'[0-9.,]'),
            ),
          ],
          decoration: decoration,
          validator: (v) {
            if (!f.required && (v ?? '').isEmpty) return null;
            final n = parseAmount(v ?? '');
            return n != null && (f.allowNegative || n >= 0)
                ? null
                : t('Geçerli bir tutar girin.');
          },
          onSaved: (v) => _values[f.key] = parseAmount(v ?? ''),
        );
        if (fill == null) return field;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            field,
            TextButton(
              onPressed: () => _amounts[f.key]!.text = fill,
              child: Text(f.fillLabel!),
            ),
          ],
        );
      case FieldKind.text:
        return TextFormField(
          initialValue: f.initial?.toString(),
          textCapitalization: TextCapitalization.sentences,
          decoration: decoration,
          validator: (v) => f.required && (v ?? '').trim().length < 2
              ? t('En az 2 karakter girin.')
              : null,
          onSaved: (v) => _values[f.key] = (v ?? '').trim(),
        );
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(
      20,
      20,
      20,
      MediaQuery.viewInsetsOf(context).bottom + 20,
    ),
    child: Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    widget.title,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final f in widget.fields.where(_shown)) ...[
                    _field(f),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!, style: TextStyle(color: context.expense)),
            ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _busy ? null : _save,
            child: Text(
              widget.submitLabel ??
                  (_busy ? t('Kaydediliyor…') : t('Kaydet')),
            ),
          ),
        ],
      ),
    ),
  );
}
