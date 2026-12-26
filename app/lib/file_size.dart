/// «4,4 MB», with the units Android shows. Whole numbers from 100 MB on, where
/// a decimal says nothing.
String megabytes(int bytes) {
  final mb = bytes / (1024 * 1024);
  return '${mb.toStringAsFixed(mb < 99.95 ? 1 : 0).replaceAll('.', ',')} MB';
}
