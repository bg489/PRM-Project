import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'api_client.dart';

class RealtimeEvent {
  final String type;
  final Map<String, dynamic> data;

  const RealtimeEvent({required this.type, required this.data});
}

class AppRealtimeService {
  AppRealtimeService._();

  static final AppRealtimeService instance = AppRealtimeService._();

  final StreamController<RealtimeEvent> _events =
      StreamController<RealtimeEvent>.broadcast();
  final ValueNotifier<bool> isConnected = ValueNotifier(false);

  Stream<RealtimeEvent> get events => _events.stream;

  http.Client? _client;
  StreamSubscription<String>? _lineSubscription;
  Timer? _reconnectTimer;
  String? _userId;
  bool _manualStop = true;
  bool _isConnecting = false;
  int _generation = 0;

  Future<void> connect(String userId) async {
    if (_userId == userId &&
        (_isConnecting || isConnected.value || _lineSubscription != null)) {
      return;
    }

    await disconnect();
    _manualStop = false;
    _userId = userId;
    final generation = ++_generation;
    unawaited(_openConnection(generation));
  }

  Future<void> reconnect() async {
    final userId = _userId;
    if (userId == null) return;
    await disconnect(keepUser: true);
    _manualStop = false;
    final generation = ++_generation;
    unawaited(_openConnection(generation));
  }

  Future<void> disconnect({bool keepUser = false}) async {
    _manualStop = true;
    _generation += 1;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _lineSubscription?.cancel();
    _lineSubscription = null;
    _client?.close();
    _client = null;
    _isConnecting = false;
    isConnected.value = false;
    if (!keepUser) _userId = null;
  }

  Future<void> _openConnection(int generation) async {
    if (_manualStop || generation != _generation || _isConnecting) return;
    _isConnecting = true;

    try {
      final token = await apiClient.getToken();
      if (token == null || token.isEmpty) {
        throw StateError('Không tìm thấy phiên đăng nhập realtime.');
      }
      if (_manualStop || generation != _generation) return;

      final client = http.Client();
      _client = client;
      final request =
          http.Request('GET', Uri.parse('${apiClient.baseUrl}/realtime/events'))
            ..headers.addAll({
              'Accept': 'text/event-stream',
              'Cache-Control': 'no-cache',
              'Authorization': 'Bearer $token',
            });

      final response = await client.send(request);
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw StateError('Realtime HTTP ${response.statusCode}');
      }
      if (_manualStop || generation != _generation) {
        client.close();
        return;
      }

      _isConnecting = false;
      isConnected.value = true;

      var eventType = 'message';
      final dataLines = <String>[];
      _lineSubscription = response.stream
          .transform(utf8.decoder)
          .transform(const LineSplitter())
          .listen(
            (line) {
              if (line.isEmpty) {
                _emitEvent(eventType, dataLines);
                eventType = 'message';
                dataLines.clear();
                return;
              }
              if (line.startsWith(':')) return;
              if (line.startsWith('event:')) {
                eventType = line.substring(6).trim();
              } else if (line.startsWith('data:')) {
                dataLines.add(line.substring(5).trimLeft());
              }
            },
            onError: (_) => _handleDisconnected(generation),
            onDone: () => _handleDisconnected(generation),
            cancelOnError: true,
          );
    } catch (_) {
      _handleDisconnected(generation);
    } finally {
      if (generation == _generation) _isConnecting = false;
    }
  }

  void _emitEvent(String type, List<String> dataLines) {
    if (dataLines.isEmpty || _events.isClosed) return;
    try {
      final decoded = jsonDecode(dataLines.join('\n'));
      if (decoded is Map<String, dynamic>) {
        _events.add(RealtimeEvent(type: type, data: decoded));
      }
    } catch (_) {
      // Ignore malformed events and keep the stream alive.
    }
  }

  void _handleDisconnected(int generation) {
    if (generation != _generation) return;
    _lineSubscription = null;
    _client?.close();
    _client = null;
    isConnected.value = false;
    _scheduleReconnect(generation);
  }

  void _scheduleReconnect(int generation) {
    if (_manualStop || generation != _generation || _userId == null) return;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 2), () {
      if (_manualStop || generation != _generation) return;
      unawaited(_openConnection(generation));
    });
  }
}

final appRealtimeService = AppRealtimeService.instance;
