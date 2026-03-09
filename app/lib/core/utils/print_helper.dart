import 'print_helper_io.dart'
    if (dart.library.html) 'print_helper_web.dart' as impl;
import 'print_helper_models.dart';

export 'print_helper_models.dart';

Future<bool> printDetails({
  required String title,
  List<MapEntry<String, String>> fields = const [],
  List<PrintSection> sections = const [],
}) {
  return impl.printDetails(
    title: title,
    fields: fields,
    sections: sections,
  );
}
