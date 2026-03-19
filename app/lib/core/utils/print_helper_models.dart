class PrintSection {
  const PrintSection({
    required this.title,
    required this.fields,
  });

  final String title;
  final List<MapEntry<String, String>> fields;
}

class PrintTable {
  const PrintTable({
    required this.columns,
    required this.rows,
    this.title,
    this.columnFlexes,
    this.headerFontSize,
    this.cellFontSize,
  });

  final String? title;
  final List<String> columns;
  final List<List<String>> rows;
  final List<double>? columnFlexes;
  final double? headerFontSize;
  final double? cellFontSize;
}
