import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../core/api.dart';
import '../core/config.dart';
import '../core/receipt_parser.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import 'category_chips.dart';
import 'common.dart'
    show FieldKind, FieldSpec, rows, runAction, showFormSheet;
import 'data.dart';
import 'receipt_scan.dart';
import '../core/i18n.dart' as i18n;

class TransactionsScreen extends ConsumerStatefulWidget {
  const TransactionsScreen({super.key});

  @override
  ConsumerState<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends ConsumerState<TransactionsScreen> {
  String _query = '';

  /// The chosen filters, as [transactionPagePath] sends them.
  Map<String, String> _filter = const {};
  bool get _narrowed => _query.isNotEmpty || _filter.isNotEmpty;
  Timer? _debounce;
  int _generation = 0;
  bool _loadingMore = false;
  bool _searching = false;
  String? _pageError;

  /// Pages after the first, or every page of a search or filter.
  final List<Map<String, dynamic>> _more = [];
  String? _cursor;
  bool _ownCursor = false;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _reset() {
    _generation++;
    _more.clear();
    _cursor = null;
    _ownCursor = false;
    _loadingMore = false;
    _pageError = null;
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      final query = value.trim();
      if (query == _query) return;
      setState(() {
        _query = query;
        _reset();
      });
      if (_narrowed) _load(first: true);
    });
  }

  void _setFilter(Map<String, String> filter) {
    setState(() {
      _filter = filter;
      _reset();
    });
    if (_narrowed) _load(first: true);
  }

  /// The same choices as the Filters sheet on the web.
  void _openFilters(Map<String, dynamic> data) => showFormSheet(
    context,
    title: i18n.tx(
      'İşlemleri filtrele',
      'Filter transactions',
      'Transaktionen filtern',
    ),
    submitLabel: i18n.tx(
      'Sonuçları göster',
      'Show results',
      'Ergebnisse anzeigen',
    ),
    fields: [
      FieldSpec(
        'type',
        i18n.t('Tür'),
        kind: FieldKind.choice,
        required: false,
        initial: _filter['type'] ?? '',
        options: (_) => {
          '': i18n.tx('Tüm türler', 'All types', 'Alle Arten'),
          'expense': i18n.t('Gider'),
          'income': i18n.t('Gelir'),
        },
      ),
      FieldSpec(
        'account',
        i18n.t('Hesap'),
        kind: FieldKind.choice,
        required: false,
        initial: _filter['account'] ?? '',
        options: (_) => {
          '': i18n.tx('Tüm hesaplar', 'All accounts', 'Alle Konten'),
          for (final a in rows(data['accounts'])) '${a['id']}': '${a['name']}',
        },
      ),
      FieldSpec(
        'category',
        i18n.t('Kategori'),
        kind: FieldKind.choice,
        required: false,
        initial: _filter['category'] ?? '',
        options: (_) => {
          '': i18n.tx('Tüm kategoriler', 'All categories', 'Alle Kategorien'),
          for (final c in rows(data['categories']))
            '${c['id']}': categoryLabel('${c['name']}'),
        },
      ),
      FieldSpec(
        'from',
        i18n.tx('Başlangıç tarihi', 'From date', 'Von'),
        kind: FieldKind.date,
        required: false,
        initial: _filter['from'],
      ),
      FieldSpec(
        'to',
        i18n.tx('Bitiş tarihi', 'To date', 'Bis'),
        kind: FieldKind.date,
        required: false,
        initial: _filter['to'],
      ),
    ],
    onSubmit: (v) async {
      final filter = {
        for (final e in v.entries)
          if ('${e.value ?? ''}'.isNotEmpty) e.key: '${e.value}',
      };
      final from = filter['from'], to = filter['to'];
      if (from != null && to != null && from.compareTo(to) > 0) {
        throw ApiException(
          i18n.tx(
            'Bitiş tarihi başlangıçtan önce olamaz.',
            'The end date cannot be before the start date.',
            'Das Enddatum darf nicht vor dem Startdatum liegen.',
          ),
        );
      }
      if (mounted) _setFilter(filter);
    },
  );

  Future<void> _load({bool first = false}) async {
    if (_loadingMore) return;
    final generation = _generation;
    setState(() {
      _loadingMore = true;
      _searching = first;
      _pageError = null;
    });
    try {
      final page = await ref
          .read(apiProvider)
          .get(
            transactionPagePath(
              cursor: first ? null : _cursor,
              query: _query,
              filter: _filter,
            ),
          );
      if (!mounted || generation != _generation) return;
      setState(() {
        _more.addAll(
          (page['transactions'] as List).cast<Map<String, dynamic>>(),
        );
        _cursor = page['nextCursor'] as String?;
        _ownCursor = true;
      });
    } catch (e) {
      if (mounted && generation == _generation) {
        setState(() => _pageError = '$e');
      }
    } finally {
      if (mounted && generation == _generation) {
        setState(() {
          _loadingMore = false;
          _searching = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(transactionsProvider, (_, next) {
      if (next.isLoading) return;
      setState(_reset);
      // The provider only holds the unfiltered list.
      if (_narrowed) _load(first: true);
    });
    final data = ref.watch(transactionsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(i18n.t('İşlemler'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: TextField(
                    onChanged: _onSearch,
                    decoration: InputDecoration(
                      hintText: i18n.t('İşlemlerde ara'),
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                  ),
                ),
                Badge.count(
                  count: _filter.length,
                  isLabelVisible: _filter.isNotEmpty,
                  child: IconButton.filledTonal(
                    tooltip: i18n.tx('Filtreler', 'Filters', 'Filter'),
                    icon: const Icon(Icons.tune),
                    onPressed: data.hasValue
                        ? () => _openFilters(data.requireValue)
                        : null,
                  ),
                ),
              ],
            ),
          ),
          if (_filter.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      i18n.tx(
                        '${_filter.length} filtre etkin',
                        '${_filter.length} active filters',
                        '${_filter.length} aktive Filter',
                      ),
                      style: TextStyle(color: context.muted),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _setFilter(const {}),
                    child: Text(
                      i18n.tx(
                        'Filtreleri temizle',
                        'Clear filters',
                        'Filter zurücksetzen',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => ref.refresh(transactionsProvider.future),
              child: data.when(
                skipLoadingOnRefresh: true,
                loading: () => const LoadingList(),
                error: (e, _) => ErrorRetry(
                  message: '$e',
                  onRetry: () => ref.invalidate(transactionsProvider),
                ),
                data: _list,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// A transfer has an entry in two accounts, so it is only deleted as a whole.
  Future<void> _transfer(Map<String, dynamic> t) async {
    final delete = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(transferTitle('${t['title']}')),
        content: Text(
          i18n.tx(
            'Transferler düzenlenemez. Silersen iki hesaptaki kaydı da silinir.',
            'Transfers cannot be edited. Deleting it removes the entries in both accounts.',
            'Überweisungen können nicht bearbeitet werden. Beim Löschen werden die Einträge in beiden Konten entfernt.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(i18n.t('Vazgeç')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: TextButton.styleFrom(foregroundColor: context.expense),
            child: Text(i18n.t('Sil')),
          ),
        ],
      ),
    );
    if (delete != true || !mounted) return;
    await runAction(
      context,
      ref,
      'accounts',
      (api) => api.delete('transactions/${t['id']}'),
    );
  }

  Widget _list(Map<String, dynamic> data) {
    final items = [
      if (!_narrowed)
        ...(data['transactions'] as List).cast<Map<String, dynamic>>(),
      ..._more,
    ];
    final cursor = _narrowed || _ownCursor
        ? _cursor
        : data['nextCursor'] as String?;
    if (_searching) return const LoadingList();
    if (items.isEmpty) {
      return ListView(
        children: [
          const SizedBox(height: 120),
          Text(
            _pageError ?? i18n.t('İşlem bulunamadı.'),
            textAlign: TextAlign.center,
          ),
        ],
      );
    }
    final footer = cursor != null || _pageError != null;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (cursor != null &&
            !_loadingMore &&
            _pageError == null &&
            n.metrics.extentAfter < 400) {
          if (!_ownCursor) _cursor = cursor;
          _load();
        }
        return false;
      },
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 112),
        itemCount: items.length + (footer ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          if (i == items.length) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Center(
                child: _pageError != null
                    ? TextButton(
                        onPressed: () {
                          if (!_ownCursor) _cursor = cursor;
                          _load();
                        },
                        child: Text(
                          i18n.t('Daha fazla yüklenemedi. Tekrar dene'),
                        ),
                      )
                    : const CircularProgressIndicator(),
              ),
            );
          }
          final t = items[i];
          final day = '${t['transactionDate']}';
          final hasAccount = '${t['accountId'] ?? ''}'.isNotEmpty;
          final card = Card(
            child: TransactionTile(
              title: transferTitle('${t['title']}'),
              subtitle: [
                categoryLabel('${t['category']}'),
                if (hasAccount) '${t['accountName']}',
              ].join(' · '),
              amount: t['amount'] as num,
              isIncome: t['type'] == 'income',
              currency: '${t['currency'] ?? 'TRY'}',
              onTap: () => t['isTransfer'] == true
                  ? _transfer(t)
                  : showEditTransaction(context, t),
            ),
          );
          if (i > 0 && '${items[i - 1]['transactionDate']}' == day) return card;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(4, i == 0 ? 4 : 12, 4, 8),
                child: Semantics(
                  header: true,
                  child: Text(
                    dayHeading(day, DateTime.now()),
                    style: TextStyle(
                      color: context.muted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              card,
            ],
          );
        },
      ),
    );
  }
}

/// "Bugün", "Dün", "12 Aralık", with the year for other years.
String dayHeading(String iso, DateTime now) {
  final date = DateTime.tryParse(iso);
  if (date == null) return iso;
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
  if (days == 0) return i18n.tx('Bugün', 'Today', 'Heute');
  if (days == 1) return i18n.tx('Dün', 'Yesterday', 'Gestern');
  final locale = i18n.I18n.locale;
  return (date.year == now.year
          ? DateFormat.MMMMd(locale)
          : DateFormat.yMMMMd(locale))
      .format(date);
}

/// [type] and [accountId] preset the new entry, e.g. "Para ekle" on an
/// account opens it as income into that account.
Future<void> showAddTransaction(
  BuildContext context, {
  String? type,
  String? accountId,
}) => _showSheet(context, null, type: type, accountId: accountId);

Future<void> showEditTransaction(
  BuildContext context,
  Map<String, dynamic> transaction,
) => _showSheet(context, transaction);

Future<void> _showSheet(
  BuildContext context,
  Map<String, dynamic>? existing, {
  String? type,
  String? accountId,
}) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  useRootNavigator: true,
  useSafeArea: true,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => _AddSheet(existing, type: type, accountId: accountId),
);

/// Plain editable text that [parseAmount] reads back to the same value.
String amountText(num amount) => amount == amount.truncate()
    ? amount.toInt().toString()
    : amount.toString().replaceAll('.', ',');

class _AddSheet extends ConsumerStatefulWidget {
  const _AddSheet(this.existing, {this.type, this.accountId});

  final Map<String, dynamic>? existing;
  final String? type;
  final String? accountId;

  @override
  ConsumerState<_AddSheet> createState() => _AddSheetState();
}

class _AddSheetState extends ConsumerState<_AddSheet> {
  final _form = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _note = TextEditingController();
  String _type = 'expense';
  String? _category;

  /// The description last filled in from a category; the user can change it.
  String _autoTitle = '';

  void _fillTitle(String label) {
    final next = titleForCategory(_title.text, _autoTitle, label);
    if (next == _title.text) return;
    _autoTitle = next;
    _title.text = next;
  }

  String? _account;
  String? _error;
  DateTime _date = DateTime.now();
  bool _busy = false;
  bool _scanning = false;
  bool _saveItems = false;
  ParsedReceipt? _scan;
  String? _scanId;

  bool get _editing => widget.existing != null;

  Future<void> _scanReceipt() async {
    setState(() {
      _scanning = true;
      _error = null;
    });
    try {
      final scan = await scanReceipt();
      if (scan == null || !mounted) return;
      if (scan.total == null && scan.date == null && scan.merchant == null) {
        setState(
          () => _error = i18n.t(
            'Fiş okunamadı. Daha aydınlık bir fotoğraf dene.',
          ),
        );
        return;
      }
      setState(() {
        _scan = scan;
        _scanId = newScanId();
        _saveItems = false;
        if (_type != 'expense') {
          _category = null;
          _fillTitle('');
        }
        _type = 'expense';
        if (scan.total != null) _amount.text = amountText(scan.total!);
        if ((scan.merchant ?? '').length >= 2) _title.text = scan.merchant!;
        final date = DateTime.tryParse(scan.date ?? '');
        if (date != null) _date = date;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _error = i18n.t('Fiş taranamadı. Tekrar dene.'));
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _container = ProviderScope.containerOf(context, listen: false);
    if (widget.type == 'income') _type = 'income';
    _account = widget.accountId;
    final t = widget.existing;
    if (t == null) return;
    _type = t['type'] == 'income' ? 'income' : 'expense';
    _amount.text = amountText(t['amount'] as num);
    _title.text = '${t['title']}';
    _note.text = t['note'] is String ? t['note'] as String : '';
    final category = '${t['categoryId'] ?? ''}';
    final account = '${t['accountId'] ?? ''}';
    _category = category.isEmpty ? null : category;
    _account = account.isEmpty ? null : account;
    _date = DateTime.tryParse('${t['transactionDate']}') ?? _date;
  }

  @override
  void dispose() {
    _amount.dispose();
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final d = _date;
    final date =
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final body = <String, dynamic>{
      'type': _type,
      'amount': parseAmount(_amount.text),
      'title': _title.text.trim(),
      'category': _category,
      'account': _account ?? '',
      'date': date,
      // The API clears the note when it is empty.
      'note': _note.text.trim(),
    };
    final api = ref.read(apiProvider);
    final scan = _scan;
    if (!_editing && scan != null && _type == 'expense') {
      await _write(
        () => api.post(
          'receipts',
          receiptRequest(
            scan: scan,
            scanId: _scanId!,
            title: _title.text.trim(),
            category: _category!,
            account: _account,
            total: parseAmount(_amount.text)!,
            date: date,
            includeItems: _saveItems,
          ),
        ),
        retrySafe: true,
      );
      return;
    }
    await _write(
      () => _editing
          ? api.patch('transactions/${widget.existing!['id']}', body)
          : api.post('transactions', body, requestId: _requestId),
      retrySafe: true,
    );
  }

  /// One ID per form, so pressing Kaydet again after a lost response is safe.
  final String _requestId = newScanId();

  Future<void> _delete() async {
    final hasReceipt = widget.existing!['hasReceipt'] == true;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(i18n.t('İşlem silinsin mi?')),
        content: Text(
          hasReceipt
              ? i18n.t('Bu işlem ve eklenmiş fişi kalıcı olarak silinecek.')
              : i18n.t('Bu işlem kalıcı olarak silinecek.'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(i18n.t('Vazgeç')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            style: TextButton.styleFrom(foregroundColor: context.expense),
            child: Text(i18n.t('Sil')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final api = ref.read(apiProvider);
    await _write(() => api.delete('transactions/${widget.existing!['id']}'));
  }

  /// With [retrySafe] the server ignores a repeated request, so after a lost
  /// response the form stays open and the user can simply save again.
  Future<void> _write(
    Future<Object?> Function() action, {
    bool retrySafe = false,
  }) async {
    try {
      await action();
      HapticFeedback.mediumImpact();
      if (mounted) Navigator.pop(context);
      _refreshLists();
    } on ApiException catch (e) {
      if (e.outcomeUnknown && retrySafe) {
        if (mounted) {
          setState(() {
            _error = i18n.t(
              'Yanıt alınamadı. Kaydet\'e tekrar basabilirsin, işlem iki kez eklenmez.',
            );
            _busy = false;
          });
        }
      } else if (e.outcomeUnknown) {
        if (mounted) {
          final messenger = ScaffoldMessenger.of(context);
          Navigator.pop(context);
          messenger.showSnackBar(SnackBar(content: Text(e.message)));
        }
        _refreshLists();
      } else if (mounted) {
        setState(() {
          _error = e.message;
          _busy = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _busy = false;
        });
      }
    }
  }

  void _refreshLists() {
    _container.invalidate(transactionsProvider);
    _container.invalidate(dashboardProvider);
  }

  // Still valid after the sheet closes, unlike ref.
  late final ProviderContainer _container;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final earliest = DateTime(2015);
    final latest = now.add(const Duration(days: 365));
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: _date.isBefore(earliest) ? _date : earliest,
      lastDate: _date.isAfter(latest) ? _date : latest,
    );
    if (picked != null) setState(() => _date = picked);
  }

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(transactionsProvider);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        20,
        20,
        MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: options.when(
        loading: () => const SizedBox(
          height: 240,
          child: Center(child: CircularProgressIndicator()),
        ),
        error: (e, _) =>
            SizedBox(height: 240, child: Center(child: Text('$e'))),
        data: _formBody,
      ),
    );
  }

  List<Widget> _scanSummary(ParsedReceipt scan) => [
    const SizedBox(height: 8),
    Text(
      scan.tax == null
          ? i18n.t('Fişten dolduruldu. Kaydetmeden önce kontrol et.')
          : i18n.tx(
              'Fişten dolduruldu, KDV ${money(scan.tax!)}. Kaydetmeden önce kontrol et.',
              'Filled from the receipt, VAT ${money(scan.tax!)}. Check before saving.',
              'Aus dem Beleg ausgefüllt, MwSt. ${money(scan.tax!)}. Prüfe vor dem Speichern.',
            ),
      style: TextStyle(color: context.muted, fontSize: 13),
    ),
    if (scan.itemsMatchTotal)
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        value: _saveItems,
        onChanged: (v) => setState(() => _saveItems = v ?? false),
        title: Text(
          i18n.tx(
            '${scan.items.length} ürünü de kaydet',
            'Also save the ${scan.items.length} items',
            'Auch die ${scan.items.length} Artikel speichern',
          ),
        ),
        subtitle: Text(
          scan.items.take(4).map((e) => e.name).join(', '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      )
    else if (scan.items.isNotEmpty)
      Text(
        i18n.t('Ürün satırları toplamla uyuşmadığı için kaydedilmeyecek.'),
        style: TextStyle(color: context.muted, fontSize: 13),
      ),
  ];

  Widget _formBody(Map<String, dynamic> data) {
    final categories = (data['categories'] as List)
        .cast<Map<String, dynamic>>()
        .where((c) => c['type'] == _type)
        .toList();
    final accounts = [
      ...(data['accounts'] as List).cast<Map<String, dynamic>>(),
    ];
    // Archived accounts are not listed, but editing must not drop them.
    if (_account != null && !accounts.any((a) => '${a['id']}' == _account)) {
      accounts.add({
        'id': _account,
        'name': widget.existing?['accountName'] ?? i18n.t('Hesap'),
        'currency': widget.existing?['currency'],
      });
    }
    // A category outside this list must be chosen again before saving.
    if (_category != null &&
        !categories.any((c) => '${c['id']}' == _category)) {
      _category = null;
    }
    final currency =
        accounts
            .where((a) => '${a['id']}' == _account)
            .firstOrNull?['currency'] ??
        'TRY';
    final symbol = currencySymbol('$currency');
    return Form(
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
                    _editing ? i18n.t('İşlemi düzenle') : i18n.t('İşlem ekle'),
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: context.ink,
                    ),
                  ),
                  SizedBox(height: 16),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'expense',
                        label: Text(i18n.t('Gider')),
                      ),
                      ButtonSegment(
                        value: 'income',
                        label: Text(i18n.t('Gelir')),
                      ),
                    ],
                    selected: {_type},
                    onSelectionChanged: (v) => setState(() {
                      _type = v.first;
                      _category = null;
                      _fillTitle('');
                      // A receipt is always an expense.
                      if (_type != 'expense') _scan = null;
                    }),
                  ),
                  if (!_editing && AppConfig.receiptScanEnabled) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _busy || _scanning ? null : _scanReceipt,
                      icon: const Icon(Icons.document_scanner_outlined),
                      label: Text(
                        _scanning
                            ? i18n.t('Fiş okunuyor…')
                            : i18n.t('Fiş tara'),
                      ),
                    ),
                  ],
                  if (_scan != null) ..._scanSummary(_scan!),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 2,
                        child: TextFormField(
                          controller: _amount,
                          autofocus: !_editing,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          inputFormatters: [
                            FilteringTextInputFormatter.allow(
                              RegExp(r'[0-9.,]'),
                            ),
                          ],
                          decoration: InputDecoration(
                            errorMaxLines: 3,
                            labelText: i18n.t('Tutar'),
                            prefixText: '$symbol ',
                          ),
                          validator: (v) {
                            final amount = parseAmount(v ?? '');
                            return amount != null && amount > 0
                                ? null
                                : i18n.t('Geçerli bir tutar girin.');
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 3,
                        child: TextFormField(
                          controller: _title,
                          maxLength: 160,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            errorMaxLines: 3,
                            labelText: i18n.t('Açıklama'),
                            counterText: '',
                          ),
                          validator: (v) => (v ?? '').trim().length >= 2
                              ? null
                              : i18n.t('Kısa bir açıklama girin.'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  CategoryChips(
                    key: ValueKey(_type),
                    options: {
                      for (final c in categories)
                        '${c['id']}': categoryLabel('${c['name']}'),
                    },
                    value: _category,
                    onChanged: (v) => setState(() {
                      _category = v;
                      final picked = categories.firstWhere(
                        (c) => '${c['id']}' == v,
                      );
                      _fillTitle(categoryLabel('${picked['name']}'));
                    }),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: _account,
                    decoration: InputDecoration(labelText: i18n.t('Hesap')),
                    items: [
                      for (final a in accounts)
                        DropdownMenuItem(
                          value: '${a['id']}',
                          child: Text(
                            '${a['name']}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    // The amount shows the account's currency.
                    onChanged: (v) => setState(() => _account = v),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(shortDate(_date.toIso8601String())),
                  ),
                  // A scanned receipt is stored without a note.
                  if (_scan == null) ...[
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _note,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        labelText: i18n.tx(
                          'Not (isteğe bağlı)',
                          'Note (optional)',
                          'Notiz (optional)',
                        ),
                        counterText: '',
                      ),
                    ),
                  ],

                  if (_editing) ...[
                    const SizedBox(height: 8),
                    TextButton.icon(
                      onPressed: _busy ? null : _delete,
                      style: TextButton.styleFrom(
                        foregroundColor: context.expense,
                        minimumSize: const Size.fromHeight(48),
                      ),
                      icon: const Icon(Icons.delete_outline),
                      label: Text(i18n.t('İşlemi sil')),
                    ),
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
            child: Text(_busy ? i18n.t('Kaydediliyor…') : i18n.t('Kaydet')),
          ),
        ],
      ),
    );
  }
}

/// Transfers and balance adjustments are saved with English titles
/// ("Transfer to Cash"); show them in the app's language. Any other title is shown as the user wrote it.
String transferTitle(String title) {
  if (title == 'Balance adjustment') {
    return i18n.tx('Bakiye düzeltme', title, 'Saldokorrektur');
  }
  final match = RegExp(r'^Transfer (to|from) (.+)$').firstMatch(title);
  if (match == null) return title;
  final account = match.group(2)!;
  return match.group(1) == 'to'
      ? i18n.tx('$account hesabına transfer', title, 'Übertrag an $account')
      : i18n.tx('$account hesabından transfer', title, 'Übertrag von $account');
}
