enum DiffKind { same, added, removed }

class DiffLine {
  final DiffKind kind;
  final String text;

  const DiffLine(this.kind, this.text);
}

/// Lightweight line-by-line diff generator for comparing two text/code files.
class DiffHelper {
  DiffHelper._();

  static List<DiffLine> diff(String a, String b) {
    final linesA = a.split('\n');
    final linesB = b.split('\n');
    final result = <DiffLine>[];
    var i = 0;
    var j = 0;

    while (i < linesA.length && j < linesB.length) {
      if (linesA[i] == linesB[j]) {
        result.add(DiffLine(DiffKind.same, linesA[i]));
        i++;
        j++;
      } else if (j + 1 < linesB.length && linesA[i] == linesB[j + 1]) {
        result.add(DiffLine(DiffKind.added, linesB[j]));
        j++;
      } else if (i + 1 < linesA.length && linesA[i + 1] == linesB[j]) {
        result.add(DiffLine(DiffKind.removed, linesA[i]));
        i++;
      } else {
        result.add(DiffLine(DiffKind.removed, linesA[i]));
        result.add(DiffLine(DiffKind.added, linesB[j]));
        i++;
        j++;
      }
    }
    while (i < linesA.length) {
      result.add(DiffLine(DiffKind.removed, linesA[i++]));
    }
    while (j < linesB.length) {
      result.add(DiffLine(DiffKind.added, linesB[j++]));
    }
    return result;
  }
}
