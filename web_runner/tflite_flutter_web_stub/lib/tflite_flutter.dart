/// TensorFlow Lite needs dart:ffi, which browsers do not have. Loading a model
/// fails here, and GoLahore then uses its own non-AI fallback.
class Interpreter {
  Interpreter._();

  static Future<Interpreter> fromAsset(String assetName) async =>
      throw UnsupportedError('TensorFlow Lite is not available on web');

  void run(Object input, Object output) =>
      throw UnsupportedError('TensorFlow Lite is not available on web');

  void close() {}
}
