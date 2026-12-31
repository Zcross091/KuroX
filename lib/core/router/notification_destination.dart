String? downloadNotificationRoute(String payload) {
  final parts = payload.split(':');
  if (parts.length < 3 ||
      parts.length > 4 ||
      parts.first != 'download' ||
      int.tryParse(parts[2]) == null ||
      !const {'queue', 'library'}.contains(parts[1])) {
    return null;
  }
  String? path;
  if (parts.length == 4 && parts[1] == 'library') {
    try {
      path = Uri.decodeComponent(parts[3]);
    } catch (_) {}
  }
  return Uri(
    path: '/downloads',
    queryParameters: {
      'tab': parts[1],
      'notification': parts[2],
      if (path != null && path.isNotEmpty) 'file': path,
    },
  ).toString();
}
