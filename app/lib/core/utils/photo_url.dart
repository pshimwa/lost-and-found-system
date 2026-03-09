String resolvePhotoUrl(String baseUrl, String? rawPath) {
  final path = (rawPath ?? '').trim();
  if (path.isEmpty) {
    return '';
  }

  final direct = Uri.tryParse(path);
  if (direct != null && direct.hasScheme) {
    return direct.toString();
  }

  final normalizedBase = baseUrl.endsWith('/') ? baseUrl : '$baseUrl/';
  final normalizedPath = path.startsWith('/') ? path.substring(1) : path;
  return Uri.parse(normalizedBase).resolve(normalizedPath).toString();
}
