import 'dart:async';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:matrix/matrix.dart' as mx;
import 'route_coordinator.dart';

/// Waiting for the next poll and applying local events say nothing about reachability.
bool? syncReachability(mx.SyncStatusUpdate update) {
  if (update.status == mx.SyncStatus.finished) return true;
  if (update.status != mx.SyncStatus.error) return null;
  final error = update.error?.exception;
  if (error is mx.MatrixException && error.response != null) {
    return !const {502, 503, 504}.contains(error.response!.statusCode);
  }
  final cause = error is mx.SyncConnectionException
      ? error.originalException
      : error;
  if (cause is http.RequestAbortedException) return null;
  if (error is mx.SyncConnectionException ||
      cause is TimeoutException ||
      cause is http.ClientException) {
    return false;
  }
  return null;
}

class RouteStatusBanner extends StatelessWidget {
  final RouteCoordinator coordinator;
  final bool syncOnline;
  const RouteStatusBanner({
    super.key,
    required this.coordinator,
    required this.syncOnline,
  });

  @override
  Widget build(BuildContext context) => StreamBuilder<RouteState>(
    stream: coordinator.changes,
    initialData: coordinator.state,
    builder: (context, _) {
      final busy =
          coordinator.state == RouteState.checking ||
          coordinator.state == RouteState.recovering;
      final String message;
      if (coordinator.state == RouteState.closed) {
        return const SizedBox.shrink();
      }
      if (busy &&
          (!syncOnline || coordinator.route(RouteService.matrix) == null)) {
        message = 'Восстанавливаем соединение';
      } else if (coordinator.route(RouteService.matrix) == null ||
          !syncOnline) {
        message = 'Нет связи · сообщения сохраняются в зашифрованной очереди';
      } else if (coordinator.route(RouteService.control) == null) {
        message = 'Сервис звонков временно недоступен';
      } else {
        return const SizedBox.shrink();
      }
      final colors = Theme.of(context).colorScheme;
      return Material(
        color: colors.secondaryContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 8,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  message,
                  style: TextStyle(color: colors.onSecondaryContainer),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: colors.onSecondaryContainer,
                  minimumSize: const Size(88, 48),
                ),
                onPressed: busy ? null : coordinator.recover,
                child: const Text('Повторить'),
              ),
            ],
          ),
        ),
      );
    },
  );
}
