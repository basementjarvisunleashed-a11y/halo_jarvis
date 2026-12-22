/// Wraps/paginates answer text for Halo's 256x256 round display.
/// Dogica glyphs advance 8px (see simple_brilliant_app TextUtils), so
/// 26 chars/line keeps text inside the circle's safe chord.
class HudPager {
  HudPager({this.charsPerLine = 26, this.linesPerPage = 6});

  final int charsPerLine;
  final int linesPerPage;

  List<String> _lines = [];
  int _page = 0;
  String _lastText = '';

  int get pageCount =>
      _lines.isEmpty ? 1 : (_lines.length + linesPerPage - 1) ~/ linesPerPage;
  int get pageIndex => _page;

  void setText(String text) {
    _lastText = text;
    _lines = _wrap(text);
    _page = 0;
  }

  /// Streaming update: replace text without yanking the reader back to
  /// page 1 on every token batch. Page is clamped to the new page count.
  void updateStreamingText(String text) {
    if (text == _lastText) return; // coalesced render, nothing new
    _lastText = text;
    _lines = _wrap(text);
    if (_page >= pageCount) _page = pageCount - 1;
    if (_page < 0) _page = 0;
  }

  void clear() {
    _lastText = '';
    _lines = [];
    _page = 0;
  }

  bool next() {
    if (_page + 1 >= pageCount) return false;
    _page++;
    return true;
  }

  bool previous() {
    if (_page <= 0) return false;
    _page--;
    return true;
  }

  /// Page body plus a footer line, ready for TxPlainText.
  String currentPageText() {
    if (_lines.isEmpty) return ' ';
    final start = _page * linesPerPage;
    final end = (start + linesPerPage).clamp(0, _lines.length);
    final body = _lines.sublist(start, end).join('\n');
    if (pageCount <= 1) return body;
    return '$body\n-- ${_page + 1}/$pageCount  click:next --';
  }

  List<String> _wrap(String text) {
    final out = <String>[];
    for (final rawLine in text.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      var current = '';
      for (final word in line.split(RegExp(r'\s+'))) {
        var w = word;
        while (w.length > charsPerLine) {
          if (current.isNotEmpty) {
            out.add(current);
            current = '';
          }
          out.add(w.substring(0, charsPerLine));
          w = w.substring(charsPerLine);
        }
        if (current.isEmpty) {
          current = w;
        } else if (current.length + 1 + w.length <= charsPerLine) {
          current = '$current $w';
        } else {
          out.add(current);
          current = w;
        }
      }
      if (current.isNotEmpty) out.add(current);
    }
    return out;
  }
}
