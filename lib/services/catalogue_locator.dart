import '../api/xmly_client.dart';
import '../api/xmly_discovery.dart';
import '../models/xmly_models.dart';
import 'app_log.dart';

int? trackOrdinal(Track track) {
  AppLog.instance.trace("lib/services/catalogue_locator.dart::trackOrdinal");
  return track.officialPosition ?? xmlyPositive(track.orderNo);
}

List<int> catalogueHintPages(
  CatalogueLocationHint hint, {
  required String albumId,
  required String trackId,
  required int total,
  int pageSize = xmlyAlbumPageSize,
}) {
  AppLog.instance.trace(
    'lib/services/catalogue_locator.dart::catalogueHintPages',
  );
  try {
    if (xmlyIdentifier(hint.albumId) != xmlyIdentifier(albumId) ||
        xmlyIdentifier(hint.trackId) != xmlyIdentifier(trackId)) {
      return const [];
    }
  } on XmlyException {
    return const [];
  }
  if (hint.sort != 0 ||
      hint.page < 1 ||
      hint.pageSize < 1 ||
      hint.indexInList < 0 ||
      hint.indexInList >= hint.pageSize ||
      total < 1 ||
      pageSize < 1) {
    return const [];
  }
  final offset = hint.absoluteOffset;
  if (offset < 0 || offset >= total) return const [];
  return {
    offset ~/ pageSize + 1,
    (total - 1 - offset) ~/ pageSize + 1,
  }.toList();
}

bool cataloguePageContainsTarget(
  AlbumPage page,
  String albumId,
  String trackId,
) {
  AppLog.instance.trace(
    'lib/services/catalogue_locator.dart::cataloguePageContainsTarget',
  );
  return page.album.id == albumId &&
      page.tracks.any((track) {
        AppLog.instance.trace(
          'lib/services/catalogue_locator.dart::cataloguePageContainsTarget.closure#1',
        );
        return track.id == trackId && track.albumId == albumId;
      });
}

Future<AlbumPage> locateCatalogueTarget({
  required XmlyClient client,
  required String albumId,
  required Track target,
  required bool ascending,
  required bool Function() isCurrent,
  void Function(Object error, StackTrace stack)? onHintError,
}) async {
  AppLog.instance.trace(
    'lib/services/catalogue_locator.dart::locateCatalogueTarget',
  );
  const missing = XmlyException(
    'track_position_missing',
    '无法确定这集在专辑中的位置，请重新定位',
  );
  void check() {
    AppLog.instance.trace(
      'lib/services/catalogue_locator.dart::locateCatalogueTarget.check',
    );
    if (!isCurrent()) throw const XmlyException('request_cancelled', '请求已取消');
  }

  final pages = <int, AlbumPage>{};
  Future<AlbumPage> read(int page) async {
    AppLog.instance.trace(
      'lib/services/catalogue_locator.dart::locateCatalogueTarget.read',
    );
    check();
    final cached = pages[page];
    if (cached != null) return cached;
    final result = await client.album(
      albumId,
      page: page,
      pageSize: xmlyAlbumPageSize,
      ascending: ascending,
    );
    check();
    if (result.album.id != albumId || result.page != page) throw missing;
    pages[page] = result;
    return result;
  }

  Future<AlbumPage?> ordinalPage(Track track) async {
    AppLog.instance.trace(
      'lib/services/catalogue_locator.dart::locateCatalogueTarget.ordinalPage',
    );
    final ordinal = trackOrdinal(track);
    if (track.id != target.id ||
        track.albumId != albumId ||
        ordinal == null ||
        ordinal > xmlyMaxPage * xmlyAlbumPageSize) {
      return null;
    }
    var result = await read((ordinal - 1) ~/ xmlyAlbumPageSize + 1);
    if (ordinal > result.total) return null;
    if (!ascending) {
      result = await read((result.total - ordinal) ~/ xmlyAlbumPageSize + 1);
    }
    return cataloguePageContainsTarget(result, albumId, target.id)
        ? result
        : null;
  }

  check();
  if (target.albumId != albumId) throw missing;
  if (trackOrdinal(target) != null) {
    final result = await ordinalPage(target);
    if (result != null) return result;
  } else {
    try {
      final hint = await XmlyDiscovery(
        client,
      ).locateTrack(albumId: albumId, trackId: target.id);
      check();
      final first = await read(1);
      for (final page in catalogueHintPages(
        hint,
        albumId: albumId,
        trackId: target.id,
        total: first.total,
      )) {
        final result = await read(page);
        if (cataloguePageContainsTarget(result, albumId, target.id)) {
          return result;
        }
      }
    } catch (error, stack) {
      check();
      onHintError?.call(error, stack);
    }
  }
  check();
  final track = await client.track(target.id);
  check();
  final result = await ordinalPage(track);
  if (result == null) throw missing;
  return result;
}
