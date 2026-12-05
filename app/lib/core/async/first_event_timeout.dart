import 'dart:async';

/// Applies [timeout] only until the first source event.
///
/// Firestore snapshot streams are long-lived and may legitimately be idle for
/// minutes after their first snapshot. A normal `Stream.timeout` would turn
/// that healthy idle period into an error, so only the initial connection is
/// bounded here.
Stream<T> timeoutFirstEvent<T>(Stream<T> source, Duration timeout) {
  late StreamController<T> controller;
  StreamSubscription<T>? subscription;
  Timer? timer;
  var finished = false;

  void finish() {
    if (finished) {
      return;
    }
    finished = true;
    timer?.cancel();
    controller.close();
  }

  controller = StreamController<T>(
    onListen: () {
      timer = Timer(timeout, () {
        if (finished) {
          return;
        }
        controller.addError(
          TimeoutException(
            'No initial stream event within ${timeout.inSeconds}s',
            timeout,
          ),
        );
        unawaited(subscription?.cancel());
        finish();
      });
      subscription = source.listen(
        (event) {
          timer?.cancel();
          controller.add(event);
        },
        onError: (Object error, StackTrace stackTrace) {
          timer?.cancel();
          controller.addError(error, stackTrace);
          unawaited(subscription?.cancel());
          finish();
        },
        onDone: finish,
      );
    },
    onCancel: () async {
      timer?.cancel();
      await subscription?.cancel();
    },
  );

  return controller.stream;
}
