/// A prior Android grant does not imply consent to switch audio sources.
Future<bool> confirmLectureAccess({
  required Future<bool?> Function() prompt,
  required bool Function() current,
}) async {
  if (!current()) return false;
  final accepted = await prompt();
  return accepted == true && current();
}
