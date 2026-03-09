class PrintSection {
  const PrintSection({
    required this.title,
    required this.fields,
  });

  final String title;
  final List<MapEntry<String, String>> fields;
}
