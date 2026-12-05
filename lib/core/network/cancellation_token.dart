/// Thrown when an asynchronous operation or HTTP request is cancelled.
class CancelledException implements Exception {
  final String message;
  const CancelledException([this.message = 'Operation cancelled']);

  @override
  String toString() => 'CancelledException: $message';
}

/// Token passed through asynchronous call chains to support cooperative cancellation.
class CancellationToken {
  bool _isCancelled = false;
  String? _reason;
  final List<void Function()> _listeners = [];

  bool get isCancelled => _isCancelled;
  String? get reason => _reason;

  /// Throws [CancelledException] if this token has been cancelled.
  void throwIfCancelled() {
    if (_isCancelled) {
      throw CancelledException(_reason ?? 'Operation cancelled');
    }
  }

  /// Cancels the token and notifies all registered listeners.
  void cancel([String? reason]) {
    if (_isCancelled) return;
    _isCancelled = true;
    _reason = reason;
    for (final listener in List.of(_listeners)) {
      try {
        listener();
      } catch (_) {}
    }
    _listeners.clear();
  }

  /// Registers a callback to be invoked when the token is cancelled.
  /// If already cancelled, the callback is invoked immediately.
  void onCancel(void Function() callback) {
    if (_isCancelled) {
      callback();
    } else {
      _listeners.add(callback);
    }
  }
}
