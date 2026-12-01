import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/theme.dart';
import 'side_scroll.dart';

/// Most used first, the same order as the web form.
const _popular = [
  'Groceries',
  'Dining',
  'Transport',
  'Utilities',
  'Entertainment',
  'Shopping',
  'Salary',
  'Freelance income',
  'Other income',
];

/// The description after a category is picked: the category name, unless the
/// user wrote their own text. [auto] is the last text filled in this way.
String titleForCategory(String title, String auto, String label) =>
    title.trim().isEmpty || title == auto ? label : title;

/// [options] (id to label) with the most used categories first.
List<MapEntry<String, String>> orderCategories(Map<String, String> options) {
  final rank = {
    for (final (index, name) in _popular.indexed) categoryLabel(name): index,
  };
  final popular =
      options.entries.where((o) => rank.containsKey(o.value)).toList()
        ..sort((a, b) => rank[a.value]!.compareTo(rank[b.value]!));
  return [
    ...popular,
    ...options.entries.where((o) => !rank.containsKey(o.value)),
  ];
}

/// Picks one category from a row of chips that scrolls sideways.
class CategoryChips extends StatefulWidget {
  const CategoryChips({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.required = true,
  });

  final Map<String, String> options;
  final String? value;
  final ValueChanged<String> onChanged;
  final bool required;

  @override
  State<CategoryChips> createState() => _CategoryChipsState();
}

class _CategoryChipsState extends State<CategoryChips> {
  final _selected = GlobalKey();

  @override
  void initState() {
    super.initState();
    // Editing an item: bring its category into view.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _selected.currentContext;
      if (chip != null) {
        Scrollable.maybeOf(chip)?.position
            .ensureVisible(chip.findRenderObject()!, alignment: 0.5);
      }
    });
  }

  @override
  Widget build(BuildContext context) => FormField<String>(
    validator: (_) => widget.required && widget.value == null
        ? tx('Kategori seçin', 'Choose a category', 'Wähle eine Kategorie')
        : null,
    builder: (state) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('Kategori'),
          style: TextStyle(color: context.muted, fontSize: 13),
        ),
        const SizedBox(height: 4),
        SideScroll(
          children: [
            for (final option in orderCategories(widget.options))
              ChoiceChip(
                key: option.key == widget.value ? _selected : null,
                label: Text(option.value),
                selected: option.key == widget.value,
                onSelected: (_) {
                  widget.onChanged(option.key);
                  state.didChange(option.key);
                },
              ),
          ],
        ),
        if (state.hasError)
          Text(
            state.errorText!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 12,
            ),
          ),
      ],
    ),
  );
}
