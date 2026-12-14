/// Waits for [future] and for [minimum], whichever takes longer, so a very fast answer
/// doesn't just flash past. A slow answer isn't delayed any further.
///
/// Errors come out too, but only after [minimum], so a wrong password feels as
/// considered as a success. The Dart twin of atLeast() in src/utils/timing.ts.
Future<T> atLeast<T>(Future<T> future, [Duration minimum = const Duration(milliseconds: 700)]) async {
  final timer = Future<void>.delayed(minimum); // starts now, alongside the request
  try {
    return await future;
  } finally {
    await timer; // runs on success and on error
  }
}
