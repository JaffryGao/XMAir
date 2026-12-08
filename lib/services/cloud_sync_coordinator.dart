import 'dart:async';
import 'dart:math' as math;

import '../api/xmly_client.dart';
import '../api/xmly_history.dart';
import '../models/xmly_models.dart';
import 'account_service.dart';
import 'app_log.dart';
import 'catalogue_locator.dart';
import 'player_service.dart';

class CloudSyncRecord {
  const CloudSyncRecord({
    required this.accountIdentity,
    required this.trackId,
    required this.albumId,
    required this.title,
    required this.albumTitle,
    required this.position,
    required this.duration,
    required this.updatedAtMs,
  });

  final String accountIdentity;
  final String trackId;
  final String albumId;
  final String title;
  final String albumTitle;
  final double position;
  final double duration;
  final int updatedAtMs;
}

class CloudSyncNotice {
  const CloudSyncNotice._({
    required this.kind,
    required this.record,
    this.rollback,
  });

  factory CloudSyncNotice.applied({
    required CloudSyncRecord record,
    required SyncRollbackSnapshot rollback,
  }) => CloudSyncNotice._(
    kind: CloudSyncNoticeKind.applied,
    record: record,
    rollback: rollback,
  );

  factory CloudSyncNotice.promptSwitch({
    required CloudSyncRecord record,
  }) => CloudSyncNotice._(
    kind: CloudSyncNoticeKind.promptSwitch,
    record: record,
  );

  final CloudSyncNoticeKind kind;
  final CloudSyncRecord record;
  final SyncRollbackSnapshot? rollback;
}

enum CloudSyncNoticeKind { applied, promptSwitch }

class CloudSyncCoordinator {
  CloudSyncCoordinator({
    required this.accounts,
    required this.player,
    required this.isBlocked,
    Future<List<Map<String, dynamic>>> Function(XmlyClient client)?
    fetchRecentRecords,
    Future<AlbumPage> Function({
      required XmlyClient client,
      required String albumId,
      required Track target,
      required bool Function() isCurrent,
    })?
    locateTarget,
    DateTime Function()? clock,
    Duration cooldown = const Duration(seconds: 15),
    Duration clockSkewTolerance = const Duration(seconds: 5),
  }) : _fetchRecentRecords =
           fetchRecentRecords ??
           ((client) => XmlyHistory(client).recentRecords(pageSize: 50)),
       _locateTarget =
           locateTarget ??
           (({
             required client,
             required albumId,
             required target,
             required isCurrent,
           }) => locateCatalogueTarget(
             client: client,
             albumId: albumId,
             target: target,
             ascending: true,
             isCurrent: isCurrent,
           )),
       _clock = clock ?? DateTime.now,
       _cooldown = cooldown,
       _clockSkewTolerance = clockSkewTolerance;

  final AccountService accounts;
  final PlayerService player;
  final bool Function() isBlocked;
  final Future<List<Map<String, dynamic>>> Function(XmlyClient client)
  _fetchRecentRecords;
  final Future<AlbumPage> Function({
    required XmlyClient client,
    required String albumId,
    required Track target,
    required bool Function() isCurrent,
  })
  _locateTarget;
  final DateTime Function() _clock;
  final Duration _cooldown;
  final Duration _clockSkewTolerance;

  final _notices = StreamController<CloudSyncNotice>.broadcast();
  Stream<CloudSyncNotice> get notices => _notices.stream;

  Future<void>? _inFlight;
  DateTime? _lastCheckedAt;
  bool _closed = false;

  void close() {
    _closed = true;
    if (!_notices.isClosed) {
      unawaited(_notices.close());
    }
  }

  bool get _canRun {
    if (_closed || isBlocked() || accounts.admissionPaused) return false;
    if (player.playing || player.loading) return false;
    if (player.effectiveSettings.disableCloudResume || !player.syncHistoryEnabled) {
      return false;
    }
    if (player.isOfficialProgressFlushing) return false;
    return true;
  }

  Future<void> check({String reason = 'manual', bool force = false}) {
    if (_inFlight != null) return _inFlight!;
    final now = _clock();
    if (!force &&
        _lastCheckedAt != null &&
        now.difference(_lastCheckedAt!) < _cooldown) {
      return Future.value();
    }
    if (!_canRun) return Future.value();
    _lastCheckedAt = now;
    final work = _performCheck(reason).whenComplete(() {
      _inFlight = null;
    });
    _inFlight = work;
    return work;
  }

  Future<void> _performCheck(String reason) async {
    try {
      if (!_canRun) return;
      final startGeneration = player.generation;
      final startRequest = player.currentRequest;

      final availableClients = <(String, XmlyClient)>[];
      for (final identity in accounts.accountIds) {
        try {
          final client = accounts.clientFor(identity);
          if (client.accountAvailable) {
            availableClients.add((identity, client));
          }
        } catch (_) {
          continue;
        }
      }
      if (availableClients.isEmpty) return;

      CloudSyncRecord? bestGlobal;
      CloudSyncRecord? bestSameAlbum;
      final localAlbumId = player.sourceAlbumId;

      final results = await Future.wait(
        availableClients.map((pair) async {
          try {
            final rows = await _fetchRecentRecords(pair.$2);
            return (pair.$1, rows);
          } catch (_) {
            return (pair.$1, const <Map<String, dynamic>>[]);
          }
        }),
      );
      if (!_canRun ||
          player.generation != startGeneration ||
          player.currentRequest != startRequest) {
        return;
      }

      for (final (identity, rows) in results) {
        for (final row in rows) {
          final parsed = _parseRecord(identity, row);
          if (parsed == null) continue;
          if (bestGlobal == null || parsed.updatedAtMs > bestGlobal.updatedAtMs) {
            bestGlobal = parsed;
          }
          if (localAlbumId.isNotEmpty &&
              parsed.albumId == localAlbumId &&
              (bestSameAlbum == null ||
                  parsed.updatedAtMs > bestSameAlbum.updatedAtMs)) {
            bestSameAlbum = parsed;
          }
        }
      }

      final target = bestGlobal;
      if (target == null) return;
      // Prefer global latest; if equal timestamp, prefer same album.
      final chosen =
          (bestSameAlbum != null &&
              bestSameAlbum.updatedAtMs >= target.updatedAtMs)
          ? bestSameAlbum
          : target;

      final localAt = player.lastLocalActivityAt;
      if (chosen.updatedAtMs <= localAt + _clockSkewTolerance.inMilliseconds) {
        return;
      }
      if (player.hasPendingOfficialProgressNewerThan(
        chosen.accountIdentity,
        chosen.updatedAtMs - _clockSkewTolerance.inMilliseconds,
      )) {
        return;
      }

      final current = player.current;
      if (current != null && current.id == chosen.trackId) {
        if ((chosen.position - player.position).abs() < 5.0) return;
        final updated = await player.applyCloudSyncPosition(
          expectedGeneration: startGeneration,
          expectedRequest: startRequest,
          trackId: chosen.trackId,
          accountIdentity: chosen.accountIdentity,
          cloudPosition: chosen.position,
          cloudUpdatedAtMs: chosen.updatedAtMs,
        );
        if (updated) {
          AppLog.instance.write(
            AppLogLevel.info,
            'cloud_sync',
            'Synchronized current track position from cloud',
            data: {'reason': reason, 'trackId': chosen.trackId},
          );
        }
        return;
      }

      // Protect user-curated custom/updates queues from silent cross-track overwrite.
      final hasProtectedQueue =
          player.queue.isNotEmpty &&
          (player.queueSource == 'custom' || player.queueSource == 'updates');
      if (hasProtectedQueue) {
        if (!_closed && !_notices.isClosed) {
          _notices.add(CloudSyncNotice.promptSwitch(record: chosen));
        }
        return;
      }

      await applyRecordToPlayer(
        chosen,
        expectedGeneration: startGeneration,
        expectedRequest: startRequest,
        emitAppliedNotice: true,
      );
    } catch (error, stack) {
      AppLog.instance.write(
        AppLogLevel.warning,
        'cloud_sync',
        'Cloud sync check skipped',
        error: error,
        stackTrace: stack,
      );
    }
  }

  /// Resolves the target episode page and atomically applies [record] to the player.
  Future<SyncRollbackSnapshot?> applyRecordToPlayer(
    CloudSyncRecord record, {
    int? expectedGeneration,
    int? expectedRequest,
    bool emitAppliedNotice = false,
  }) async {
    if (_closed || isBlocked() || accounts.admissionPaused) return null;
    if (player.playing || player.loading) return null;

    final startGeneration = expectedGeneration ?? player.generation;
    final startRequest = expectedRequest ?? player.currentRequest;

    // Fast path: target episode is already in the current album queue.
    final queue = player.queue;
    final inQueueIndex = queue.indexWhere((t) => t.id == record.trackId);
    if (inQueueIndex >= 0 && player.sourceAlbumId == record.albumId) {
      final snapshot = await player.applyCloudSyncQueue(
        expectedGeneration: startGeneration,
        expectedRequest: startRequest,
        tracks: queue,
        index: inQueueIndex,
        albumId: record.albumId,
        page: player.albumPage,
        total: player.albumTotal,
        pageSize: player.albumPageSize,
        source: 'album',
        accountIdentity: record.accountIdentity,
        cloudPosition: record.position,
        cloudUpdatedAtMs: record.updatedAtMs,
        accountIdentities: {
          for (final t in queue)
            t.id: player.accountIdentityForTrack(t.id) ?? record.accountIdentity,
        },
      );
      if (snapshot != null && emitAppliedNotice && !_closed && !_notices.isClosed) {
        _notices.add(CloudSyncNotice.applied(record: record, rollback: snapshot));
      }
      return snapshot;
    }

    late final XmlyClient client;
    try {
      client = accounts.clientFor(record.accountIdentity);
    } catch (_) {
      return null;
    }
    if (!client.accountAvailable) return null;

    bool stillValid() {
      return !_closed &&
          !isBlocked() &&
          !accounts.admissionPaused &&
          !player.playing &&
          !player.loading &&
          player.generation == startGeneration &&
          player.currentRequest == startRequest &&
          client.accountAvailable;
    }

    final seedTrack = Track.fromApi({
      'trackId': record.trackId,
      'albumId': record.albumId,
      'title': record.title,
      'albumTitle': record.albumTitle,
      'duration': record.duration,
    });
    final pageResult = await _locateTarget(
      client: client,
      albumId: record.albumId,
      target: seedTrack,
      isCurrent: stillValid,
    );
    if (!stillValid()) return null;

    final index = pageResult.tracks.indexWhere((t) => t.id == record.trackId);
    if (index < 0) return null;

    final snapshot = await player.applyCloudSyncQueue(
      expectedGeneration: startGeneration,
      expectedRequest: startRequest,
      tracks: pageResult.tracks,
      index: index,
      albumId: record.albumId,
      page: pageResult.page,
      total: math.max(0, pageResult.total),
      pageSize: pageResult.pageSize,
      source: 'album',
      accountIdentity: record.accountIdentity,
      cloudPosition: record.position,
      cloudUpdatedAtMs: record.updatedAtMs,
    );
    if (snapshot != null && emitAppliedNotice && !_closed && !_notices.isClosed) {
      _notices.add(CloudSyncNotice.applied(record: record, rollback: snapshot));
    }
    return snapshot;
  }

  static CloudSyncRecord? _parseRecord(
    String accountIdentity,
    Map<String, dynamic> row,
  ) {
    final trackId = row['track_id'] as String?;
    final albumId = row['album_id'] as String?;
    final position = row['position'];
    final duration = row['duration'];
    final updatedAtMs =
        row['updated_at_ms'] as int? ??
        (row['updated_at'] is num
            ? ((row['updated_at'] as num) * 1000).round()
            : null);
    if (trackId == null ||
        trackId.isEmpty ||
        albumId == null ||
        albumId.isEmpty ||
        position is! num ||
        !position.isFinite ||
        position < 0 ||
        updatedAtMs == null ||
        updatedAtMs <= 0) {
      return null;
    }
    return CloudSyncRecord(
      accountIdentity: accountIdentity,
      trackId: trackId,
      albumId: albumId,
      title: '${row['title'] ?? ''}',
      albumTitle: '${row['album_title'] ?? ''}',
      position: position.toDouble(),
      duration: duration is num && duration.isFinite && duration >= 0
          ? duration.toDouble()
          : 0.0,
      updatedAtMs: updatedAtMs,
    );
  }
}
