Future<List<R>> mapBounded<T, R>(
  List<T> values,
  int concurrency,
  Future<R> Function(T value) convert,
) async {
  if (concurrency < 1) {
    throw ArgumentError.value(concurrency, 'concurrency', 'Must be positive.');
  }
  final output = List<R?>.filled(values.length, null);
  var next = 0;

  Future<void> worker() async {
    while (next < values.length) {
      final index = next++;
      output[index] = await convert(values[index]);
    }
  }

  await Future.wait(
    List.generate(concurrency.clamp(0, values.length), (_) => worker()),
  );
  return output.cast<R>();
}
