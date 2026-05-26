/// Replaces glyphs that default PDF fonts may not render.
String pdfSafe(String input) {
  return input
      .replaceAll('\u2014', '-') // em dash
      .replaceAll('\u2013', '-') // en dash
      .replaceAll('\u2022', '-') // bullet
      .replaceAll('\u2026', '...') // ellipsis
      .replaceAll('\u2192', '->') // right arrow
      .replaceAll('\u2019', "'") // right single quote
      .replaceAll('\u2018', "'") // left single quote
      .replaceAll('\u201C', '"') // left double quote
      .replaceAll('\u201D', '"') // right double quote
      .replaceAll('\u00A0', ' '); // non-breaking space
}
