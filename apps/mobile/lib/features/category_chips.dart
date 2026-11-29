import 'package:flutter/material.dart';

import '../core/i18n.dart';
import '../core/theme.dart';

/// Most used first, the same categories the web form offers as chips.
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

/// Chips shown before "Tümü" is tapped.
const collapsedCategoryCount = 6;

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

/// Picks one category with chips. The most used ones are always visible;
/// the rest open with "Tümü". A chosen category never hides.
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
  bool _showAll = false;

  @override
  Widget build(BuildContext context) {
    final ordered = orderCategories(widget.options);
    final visible = _showAll
        ? ordered
        : [
            for (final (index, option) in ordered.indexed)
              if (index < collapsedCategoryCount || option.key == widget.value)
                option,
          ];
    return FormField<String>(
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
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final option in visible)
                ChoiceChip(
                  label: Text(option.value),
                  selected: option.key == widget.value,
                  onSelected: (_) {
                    widget.onChanged(option.key);
                    state.didChange(option.key);
                  },
                ),
              if (ordered.length > collapsedCategoryCount)
                ActionChip(
                  avatar: Icon(
                    _showAll ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                  ),
                  label: Text(
                    _showAll
                        ? tx('Daha az', 'Less', 'Weniger')
                        : tx('Tümü', 'All', 'Alle'),
                  ),
                  onPressed: () => setState(() => _showAll = !_showAll),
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
}
