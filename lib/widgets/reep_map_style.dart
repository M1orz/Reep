import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

const reepMapTileUrl =
    'https://webrd0{s}.is.autonavi.com/appmaptile?lang=zh_cn&size=1&scale=1&style=8&x={x}&y={y}&z={z}';
const reepMapSubdomains = <String>['1', '2', '3', '4'];

/// Darkens the raster tiles while keeping the map readable.
Widget reepDarkTileBuilder(
  BuildContext context,
  Widget tileWidget,
  TileImage tile,
) {
  return _reepStyledTile(
    tileWidget,
    opacity: 1,
    filter: const ColorFilter.matrix(<double>[
      0.28,
      0.30,
      0.10,
      0,
      6,
      0.24,
      0.34,
      0.10,
      0,
      6,
      0.24,
      0.30,
      0.16,
      0,
      8,
      0,
      0,
      0,
      1,
      0,
    ]),
  );
}

/// Quiet, low-saturation tiles for the small home map: the geography stays
/// readable but never competes with the content drawn on top of it.
Widget reepHomeTileBuilder(
  BuildContext context,
  Widget tileWidget,
  TileImage tile,
) {
  return _reepStyledTile(
    tileWidget,
    opacity: 0.92,
    filter: const ColorFilter.matrix(<double>[
      0.165525,
      0.303875,
      0.0306,
      0,
      0.25,
      0.090525,
      0.378875,
      0.0306,
      0,
      0.25,
      0.090525,
      0.303875,
      0.1056,
      0,
      0.25,
      0,
      0,
      0,
      1,
      0,
    ]),
  );
}

Widget _reepStyledTile(
  Widget tileWidget, {
  required double opacity,
  required ColorFilter filter,
}) {
  return Opacity(
    opacity: opacity,
    child: ColorFiltered(colorFilter: filter, child: tileWidget),
  );
}
