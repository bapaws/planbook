/// 新附件的稳定链接，兼容旧客户端的笔记图片数组。
abstract final class NoteAttachmentReference {
  static const host = 'https://supa.res.bapaws.top';
  static const bucket = 'planbook-note-images';
  static final _accountPattern = RegExp(r'^[a-zA-Z0-9_-]+$');
  static final _filePattern = RegExp(r'^[0-9a-f-]{36}\.jpg$');

  static String urlFor(String account, String fileName) =>
      '$host/$bucket/$account/attachments/$fileName';

  static String? fileNameFor(String url, String account) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.isScheme('https') ||
        !uri.hasAuthority ||
        uri.origin != host ||
        uri.hasQuery ||
        uri.hasFragment) {
      return null;
    }
    final segments = uri.pathSegments;
    if (segments.length != 4 ||
        segments[0] != bucket ||
        segments[1] != account ||
        !_accountPattern.hasMatch(account) ||
        segments[2] != 'attachments' ||
        !_filePattern.hasMatch(segments[3])) {
      return null;
    }
    return segments[3];
  }
}
