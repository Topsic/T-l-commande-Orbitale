import 'package:characters/characters.dart';

/// Différence entre deux états du champ de saisie : [deleted] graphèmes
/// effacés en fin de texte, puis [inserted] ajouté.
class TextDiff {
  const TextDiff(this.deleted, this.inserted);

  final int deleted;
  final String inserted;

  /// Compare les graphèmes de [before] et [after] à partir du début : tout ce
  /// qui suit le préfixe commun est effacé puis retapé.
  static TextDiff compute(String before, String after) {
    final a = before.characters.toList();
    final b = after.characters.toList();
    var common = 0;
    while (common < a.length && common < b.length && a[common] == b[common]) {
      common++;
    }
    return TextDiff(a.length - common, b.skip(common).join());
  }

  @override
  String toString() => 'TextDiff(-$deleted, +"$inserted")';
}
