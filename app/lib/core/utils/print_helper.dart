import 'print_helper_io.dart'
    if (dart.library.html) 'print_helper_web.dart' as impl;
import 'print_helper_models.dart';

export 'print_helper_models.dart';

Future<bool> printDetails({
  required String title,
  List<MapEntry<String, String>> fields = const [],
  List<PrintSection> sections = const [],
  List<PrintTable> tables = const [],
  bool landscape = false,
  bool wideLandscape = false,
}) {
  return impl.printDetails(
    title: title,
    fields: fields,
    sections: sections,
    tables: tables,
    landscape: landscape,
    wideLandscape: wideLandscape,
  );
}
