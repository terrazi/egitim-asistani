import 'dart:async';
import 'dart:isolate';

class WorkerException implements Exception {
  WorkerException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Uzun ömürlü arka plan isolate'i. Ağır yerel modeller (konuşma tanıma,
/// seslendirme) burada çalışır; arayüz iş parçacığı hiç beklemez, ekran
/// donmaz.
///
/// İstek: [id, işlem, argüman]  Cevap: [id, true, sonuç] veya [id, false, hata]
class BackgroundWorker {
  BackgroundWorker._(this.name);

  final String name;
  final ReceivePort _port = ReceivePort();
  final Map<int, Completer<Object?>> _pending = {};
  Isolate? _isolate;
  SendPort? _requests;
  int _nextId = 0;
  bool _closed = false;

  bool get isClosed => _closed;

  static Future<BackgroundWorker> spawn(
    void Function(SendPort) entry, {
    required String name,
  }) async {
    final w = BackgroundWorker._(name);
    final ready = Completer<SendPort>();
    w._port.listen((dynamic msg) {
      if (msg is SendPort) {
        if (!ready.isCompleted) ready.complete(msg);
      } else if (msg is List && msg.length == 3 && msg[0] is int) {
        final c = w._pending.remove(msg[0] as int);
        if (c == null || c.isCompleted) return;
        if (msg[1] == true) {
          c.complete(msg[2]);
        } else {
          c.completeError(WorkerException('${msg[2]}'));
        }
      } else if (msg is List && msg.length == 2) {
        // Isolate içinde yakalanmamış hata: [hata, yığın]
        w._failAll('$name hatası: ${msg[0]}');
      } else if (msg == null) {
        // Isolate kapandı.
        w._failAll('$name durdu.');
      }
    });
    w._isolate = await Isolate.spawn(
      entry,
      w._port.sendPort,
      debugName: name,
      onExit: w._port.sendPort,
      onError: w._port.sendPort,
      errorsAreFatal: false,
    );
    w._requests = await ready.future.timeout(const Duration(seconds: 30));
    return w;
  }

  Future<Object?> call(String op, [Object? arg]) {
    final requests = _requests;
    if (_closed || requests == null) {
      return Future.error(WorkerException('$name kapalı.'));
    }
    final id = _nextId++;
    final c = Completer<Object?>();
    _pending[id] = c;
    requests.send([id, op, arg]);
    return c.future;
  }

  void _failAll(String why) {
    final all = _pending.values.toList();
    _pending.clear();
    for (final c in all) {
      if (!c.isCompleted) c.completeError(WorkerException(why));
    }
  }

  /// Önce 'free' isteğiyle yerel belleği bırakır, sonra isolate'i kapatır.
  Future<void> dispose() async {
    if (_closed) return;
    try {
      await call('free').timeout(const Duration(seconds: 5));
    } catch (_) {}
    _closed = true;
    _isolate?.kill(priority: Isolate.immediate);
    _isolate = null;
    _failAll('$name kapatıldı.');
    _port.close();
  }
}

/// Arka plan isolate'inin giriş fonksiyonu içinden çağrılır. Gelen her
/// isteği [handle] ile işler ve sonucu ana isolate'e gönderir.
void serveWorker(SendPort main, Object? Function(String op, Object? arg) handle) {
  final port = ReceivePort();
  main.send(port.sendPort);
  port.listen((dynamic msg) {
    final m = msg as List;
    final id = m[0] as int;
    final op = m[1] as String;
    try {
      main.send([id, true, handle(op, m[2])]);
    } catch (e) {
      main.send([id, false, '$e']);
    }
    if (op == 'free') port.close();
  });
}
