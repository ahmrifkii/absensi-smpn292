import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';

/// TileProvider aman untuk Web & Mobile:
/// Pada Flutter Web (`kIsWeb`), tidak menyertakan header `User-Agent` agar tidak memicu
/// CORS preflight yang ditolak server tile Google Maps.
class WebSafeNetworkTileProvider extends TileProvider {
  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    return NetworkImage(
      getTileUrl(coordinates, options),
      headers: kIsWeb ? null : headers,
    );
  }
}
