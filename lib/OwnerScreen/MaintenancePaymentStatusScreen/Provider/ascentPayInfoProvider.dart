import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive/hive.dart';
import 'package:property_care/OwnerScreen/Bottom_Screen/Home_screen/Provider/selectedPropertyProvider.dart'
    show selectedPropertyIdProvider;

/// Home Care Ascent service charge ka "Pay Now" (online) - dikhana hai ya nahi, kitna baaki.
/// GET /api/v1/owner/ascent/pay/info?property_id=
class AscentPayInfo {
  final bool isAvailable;
  final int? propertyId;
  final String propertyName;
  final num totalDue;
  final String formattedTotalDue;
  final bool allowPartial;
  final num minAmount;
  final int pendingCount;
  final String? note;

  const AscentPayInfo({
    required this.isAvailable,
    this.propertyId,
    this.propertyName = '',
    this.totalDue = 0,
    this.formattedTotalDue = '',
    this.allowPartial = true,
    this.minAmount = 1,
    this.pendingCount = 0,
    this.note,
  });

  static const none = AscentPayInfo(isAvailable: false);

  static num _num(dynamic v, [num fallback = 0]) {
    if (v is num) return v;
    return num.tryParse(v?.toString().replaceAll(',', '') ?? '') ?? fallback;
  }

  factory AscentPayInfo.fromJson(Map<String, dynamic> d) {
    final pid = d['property_id'];
    return AscentPayInfo(
      isAvailable: d['is_available'] == true,
      propertyId: pid is int ? pid : int.tryParse(pid?.toString() ?? ''),
      propertyName: d['property_name']?.toString() ?? '',
      totalDue: _num(d['total_due']),
      formattedTotalDue: d['formatted_total_due']?.toString() ?? '',
      allowPartial: d['allow_partial'] != false,
      minAmount: _num(d['min_amount'], 1),
      pendingCount: _num(d['pending_count']).toInt(),
      note: d['note']?.toString(),
    );
  }
}

const String _kApiBase = 'https://admin.ascentpms.care/api/v1';

/// Info na mile (network / purana server) to button bas nahi dikhta - screen kabhi nahi tootti
final ascentPayInfoProvider = FutureProvider.autoDispose<AscentPayInfo>((
  ref,
) async {
  final selectedPropertyId = ref.watch(selectedPropertyIdProvider);
  try {
    final box = Hive.isBoxOpen("userdata")
        ? Hive.box("userdata")
        : await Hive.openBox("userdata");
    final token = box.get("token");
    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 30),
        headers: {
          'Accept': 'application/json',
          if (token != null && token.toString().isNotEmpty)
            'Authorization': 'Bearer $token',
        },
      ),
    );
    final res = await dio.get(
      '$_kApiBase/owner/ascent/pay/info',
      queryParameters: {
        if (selectedPropertyId != null) 'property_id': selectedPropertyId,
      },
    );
    final body = res.data;
    if (body is Map && body['status'] == true && body['data'] is Map) {
      return AscentPayInfo.fromJson(Map<String, dynamic>.from(body['data']));
    }
  } catch (_) {}
  return AscentPayInfo.none;
});
