import 'package:app/core/constants/app_colors.dart';
import 'package:flutter/material.dart';

class PortalTableColumn {
  const PortalTableColumn({required this.label, this.numeric = false});

  final String label;
  final bool numeric;
}

class PortalTableRow {
  const PortalTableRow({required this.cells, this.onTap});

  final List<Widget> cells;
  final VoidCallback? onTap;
}

class PortalDataTable extends StatelessWidget {
  const PortalDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.minWidth = 720,
    this.emptyLabel = 'No records found.',
  });

  final List<PortalTableColumn> columns;
  final List<PortalTableRow> rows;
  final double minWidth;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(emptyLabel, style: TextStyle(color: Colors.grey[600])),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > minWidth
            ? constraints.maxWidth
            : minWidth;

        return SingleChildScrollView(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ConstrainedBox(
              constraints: BoxConstraints(minWidth: width),
              child: Theme(
                data: Theme.of(
                  context,
                ).copyWith(dividerColor: AppColors.lightBlueFill),
                child: DataTable(
                  showCheckboxColumn: false,
                  headingRowColor: const WidgetStatePropertyAll(
                    AppColors.lightBlueFill,
                  ),
                  dataRowMinHeight: 52,
                  dataRowMaxHeight: 60,
                  headingTextStyle: const TextStyle(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                  dataRowColor: WidgetStateProperty.resolveWith((states) {
                    if (states.contains(WidgetState.hovered)) {
                      return const Color(0xFFE8F4F8);
                    }
                    return Colors.transparent;
                  }),
                  columns: columns
                      .map(
                        (column) => DataColumn(
                          label: Text(column.label),
                          numeric: column.numeric,
                        ),
                      )
                      .toList(),
                  rows: rows.asMap().entries.map((entry) {
                    final row = entry.value;
                    return DataRow.byIndex(
                      index: entry.key,
                      onSelectChanged: row.onTap == null
                          ? null
                          : (_) => row.onTap?.call(),
                      mouseCursor: WidgetStatePropertyAll(
                        row.onTap == null
                            ? SystemMouseCursors.basic
                            : SystemMouseCursors.click,
                      ),
                      cells: row.cells.map((cell) => DataCell(cell)).toList(),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
