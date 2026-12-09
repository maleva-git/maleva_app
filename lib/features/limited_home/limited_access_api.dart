import 'package:dio/dio.dart';
import 'package:maleva/core/network/java_response.dart';
import 'package:maleva/core/utils/json_read.dart';

/// One page of an access pack (`{label, path}`); the path is the web page's path.
class LimitedMenuItem {
  const LimitedMenuItem(this.label, this.path);

  final String label;
  final String path;
}

/// An access pack of a limited role (change limited-role-access), e.g. `ZB_ENTRY`, `WAREHOUSE_STOCK`.
class LimitedPack {
  const LimitedPack({required this.key, required this.label, required this.menu});

  factory LimitedPack.fromJava(Map<String, dynamic> m) => LimitedPack(
        key: JsonRead.string(m['key']),
        label: JsonRead.string(m['label']),
        menu: [
          for (final i in JsonRead.listOfMaps(m['menu']))
            LimitedMenuItem(JsonRead.string(i['label']), JsonRead.string(i['path'])),
        ],
      );

  final String key;
  final String label;
  final List<LimitedMenuItem> menu;
}

/// The signed-in person's access, as `GET /api/limited-access/me` answers it (the same call the web makes).
class MyLimitedAccess {
  const MyLimitedAccess({required this.limited, required this.packs});

  factory MyLimitedAccess.fromJava(Map<String, dynamic> m) => MyLimitedAccess(
        limited: JsonRead.boolean(m['limited']),
        packs: JsonRead.listOfMaps(m['packs']).map(LimitedPack.fromJava).toList(),
      );

  /// The Warehouse pack, given per person by the Warehouse extra job (change warehouse-job-ports).
  static const warehousePack = 'WAREHOUSE_STOCK';

  final bool limited;
  final List<LimitedPack> packs;

  bool has(String packKey) => packs.any((p) => p.key == packKey);
}

/// The shared Java `/api/limited-access/me` (open to every limited sign-in).
class LimitedAccessApi {
  LimitedAccessApi(this._dio);

  final Dio _dio;

  Future<MyLimitedAccess> me() async {
    try {
      final response = await _dio.get<dynamic>('/api/limited-access/me');
      return MyLimitedAccess.fromJava(JsonRead.map(JavaResponse.data(response.data)));
    } on DioException catch (e) {
      throw JavaResponse.fromDio(e);
    }
  }
}
