import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'name_list_dialog.dart';
import 'reading_row.dart';

/// Reading row that gives the number of [names], and opens the whole list
/// ("Boîte de liste" in DESIGN.md, section 7).
class NameListRow extends StatelessWidget {
  const NameListRow({
    super.key,
    required this.title,
    required this.names,
    this.subtitle,
  });

  final String title;
  final List<String> names;

  /// The second line. By default, the first names.
  final String? subtitle;

  static const _shownCount = 3;

  @override
  Widget build(BuildContext context) {
    final others = names.length - _shownCount;
    final text =
        subtitle ??
        [
          names.take(_shownCount).join(', '),
          if (others > 0) 'et $others ${others == 1 ? 'autre' : 'autres'}',
        ].join(' ');
    return ReadingRow(
      title: title,
      subtitle: text.isEmpty ? null : text,
      trailing: names.isEmpty ? null : const Icon(Icons.chevron_right),
      onTap: names.isEmpty
          ? null
          : () => showDialog<void>(
              context: context,
              builder: (context) => NameListDialog(title: title, names: names),
            ),
      backgroundColor: AppColors.of(context).paper,
      showBottomHairline: true,
    );
  }
}
