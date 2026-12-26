/// Lowercase and without accents, so «lady» and «Ládý» find each other.
String plainText(String text) {
  const from = 'áàäâéèëêíìïîóòöôúùüûñ', to = 'aaaaeeeeiiiioooouuuun';
  final out = StringBuffer();
  for (final char in text.toLowerCase().split('')) {
    final i = from.indexOf(char);
    out.write(i < 0 ? char : to[i]);
  }
  return out.toString().trim();
}
