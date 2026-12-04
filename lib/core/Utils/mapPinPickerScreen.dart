import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:latlong2/latlong.dart';
import 'package:property_care/core/Utils/showMessage.dart';
import 'package:property_care/core/constant/appColor.dart';

/// Exact property location (map pin) - 3 Dec 2026.
/// Map ko khiskao taaki beech wala pin exact ghar / building par aa jaaye, ya
/// "Use my current location" (property par khade ho tab), ya area / landmark search.
/// Confirm par [PinResult] (pin + pata) wapas milta hai. Staff check-in isi pin se verify hota hai.
/// Pin ke chaaro taraf check-in radius (150 m) ka gola dikhta hai.
class PinResult {
  final LatLng point;
  final String? address;
  const PinResult(this.point, this.address);
}

class MapPinPickerScreen extends StatefulWidget {
  final LatLng? initial;
  const MapPinPickerScreen({super.key, this.initial});

  @override
  State<MapPinPickerScreen> createState() => _MapPinPickerScreenState();
}

class _MapPinPickerScreenState extends State<MapPinPickerScreen> {
  static const LatLng _defaultCenter = LatLng(10.5, 76.3); // Kerala
  static const double _checkInRadiusM = 150; // server: INSPECTION_CHECKIN_RADIUS_M
  bool _confirming = false;
  // Search se chuni jagah ka naam (pin wahin rahe to yahi naam; khiskaya to naya pata)
  String? _pickedName;
  LatLng? _pickedPoint;
  final MapController _map = MapController();
  final TextEditingController _search = TextEditingController();
  late LatLng _center;
  late double _zoom;
  bool _locating = false;
  bool _searching = false;
  List<Map<String, dynamic>> _results = [];

  @override
  void initState() {
    super.initState();
    _center = widget.initial ?? _defaultCenter;
    _zoom = widget.initial != null ? 17 : 7;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _useCurrent() async {
    setState(() => _locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        showErrorSnackBar('Please turn on location (GPS) on your phone.');
        await Geolocator.openLocationSettings();
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        showErrorSnackBar('Location permission is blocked. Please allow it in app settings.');
        await Geolocator.openAppSettings();
        return;
      }
      if (permission == LocationPermission.denied) {
        showErrorSnackBar('Location permission is needed to use your current location.');
        return;
      }
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      final p = LatLng(pos.latitude, pos.longitude);
      _map.move(p, 18);
      setState(() {
        _center = p;
        _zoom = 18;
      });
    } catch (_) {
      showErrorSnackBar('Could not get your location. Please move the map to the property instead.');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _doSearch() async {
    final q = _search.text.trim();
    if (q.length < 3) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _results = [];
    });
    try {
      final res = await Dio().get(
        'https://nominatim.openstreetmap.org/search',
        queryParameters: {'format': 'json', 'limit': 5, 'countrycodes': 'in', 'q': q},
        options: Options(headers: {'User-Agent': 'com.ascentpms.care'}),
      );
      final list = (res.data is List) ? (res.data as List) : const [];
      setState(() {
        _results = list.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
      });
      if (_results.isEmpty) {
        showErrorSnackBar('No place found. Try a nearby landmark, or move the map.');
      }
    } catch (_) {
      showErrorSnackBar('Search is not available right now. Please move the map to the property.');
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  /// Pin ka pata (OpenStreetMap). Na mile to null - pin phir bhi save hota hai.
  Future<String?> _addressOf(LatLng p) async {
    try {
      final res = await Dio().get(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'format': 'json',
          'zoom': 18,
          'addressdetails': 1,
          'lat': p.latitude,
          'lon': p.longitude,
        },
        options: Options(
          headers: {'User-Agent': 'com.ascentpms.care'},
          receiveTimeout: const Duration(seconds: 6),
          sendTimeout: const Duration(seconds: 6),
        ),
      );
      final name = (res.data is Map) ? '${res.data['display_name'] ?? ''}' : '';
      final text = name.replaceAll(RegExp(r', India$'), '').trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null;
    }
  }

  void _pick(Map<String, dynamic> r) {
    final lat = double.tryParse('${r['lat']}');
    final lng = double.tryParse('${r['lon']}');
    if (lat == null || lng == null) return;
    final p = LatLng(lat, lng);
    _map.move(p, 17);
    setState(() {
      _center = p;
      _zoom = 17;
      _results = [];
      _pickedPoint = p;
      _pickedName = '${r['display_name'] ?? ''}'.replaceAll(RegExp(r', India$'), '').trim();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.scaffoldBg,
      appBar: AppBar(
        backgroundColor: AppColors.scaffoldBg,
        elevation: 0,
        foregroundColor: AppColors.heading,
        title: Text(
          'Set Exact Location',
          style: GoogleFonts.outfit(fontSize: 18.sp, fontWeight: FontWeight.w600, color: AppColors.heading),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 4.h, 16.w, 8.h),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _search,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _doSearch(),
                    style: GoogleFonts.outfit(fontSize: 15.sp),
                    decoration: InputDecoration(
                      hintText: 'Search area / landmark',
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.r),
                        borderSide: const BorderSide(color: AppColors.borderLight),
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                SizedBox(
                  height: 46.h,
                  child: ElevatedButton(
                    onPressed: _searching ? null : _doSearch,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.heading,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                    child: _searching
                        ? SizedBox(width: 18.w, height: 18.w, child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : const Icon(Icons.search, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          if (_results.isNotEmpty)
            Container(
              margin: EdgeInsets.symmetric(horizontal: 16.w),
              constraints: BoxConstraints(maxHeight: 180.h),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _results.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (_, i) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.place_outlined),
                  title: Text('${_results[i]['display_name'] ?? ''}', style: GoogleFonts.outfit(fontSize: 13.sp)),
                  onTap: () => _pick(_results[i]),
                ),
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _map,
                  options: MapOptions(
                    initialCenter: _center,
                    initialZoom: widget.initial != null ? 17 : 7,
                    maxZoom: 19,
                    onPositionChanged: (camera, hasGesture) {
                      setState(() {
                        _center = camera.center;
                        _zoom = camera.zoom;
                      });
                    },
                  ),
                  children: [
                    TileLayer(
                      urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.ascentpms.care',
                    ),
                    // Check-in radius ka gola (staff isi ke andar check-in kar sakta hai)
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: _center,
                          radius: _checkInRadiusM,
                          useRadiusInMeter: true,
                          color: const Color(0x26AE8130),
                          borderColor: const Color(0xFFAE8130),
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                  ],
                ),
                // Beech ka pin (map khiskao, pin yahin rehta hai)
                IgnorePointer(
                  child: Center(
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 40.h),
                      child: Icon(Icons.location_on, size: 46.sp, color: AppColors.red),
                    ),
                  ),
                ),
                Positioned(
                  right: 12.w,
                  bottom: 12.h,
                  child: FloatingActionButton.extended(
                    heroTag: 'pinGps',
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.heading,
                    onPressed: _locating ? null : _useCurrent,
                    icon: _locating
                        ? SizedBox(width: 18.w, height: 18.w, child: const CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.my_location),
                    label: Text('Use my current location', style: GoogleFonts.outfit(fontSize: 13.sp)),
                  ),
                ),
                Positioned(
                  left: 8.w,
                  bottom: 4.h,
                  child: Text('© OpenStreetMap', style: GoogleFonts.outfit(fontSize: 10.sp, color: Colors.black54)),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(16.w, 10.h, 16.w, 12.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Move the map so the red pin is exactly on the house / building. Staff can check in only inside the circle (${_checkInRadiusM.toInt()} m).',
                    style: GoogleFonts.outfit(fontSize: 13.sp, color: AppColors.textSecondary),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    '${_center.latitude.toStringAsFixed(6)}, ${_center.longitude.toStringAsFixed(6)}',
                    style: GoogleFonts.outfit(fontSize: 13.sp, fontWeight: FontWeight.w600, color: AppColors.heading),
                  ),
                  SizedBox(height: 10.h),
                  SizedBox(
                    height: 50.h,
                    child: ElevatedButton(
                      onPressed: _confirming
                          ? null
                          : () async {
                              // Door se (pura sheher dikh raha ho) pin galat lagta hai
                              if (_zoom < 15) {
                                showErrorSnackBar('Please zoom in and place the pin exactly on the property.');
                                return;
                              }
                              setState(() => _confirming = true);
                              final point = _center;
                              // Pin search wali jagah par hi hai (10 m tak) to wahi naam, warna is pin ka pata
                              final samePick = _pickedPoint != null &&
                                  (_pickedName ?? '').isNotEmpty &&
                                  const Distance().as(LengthUnit.Meter, _pickedPoint!, point) <= 10;
                              final address = samePick ? _pickedName : await _addressOf(point);
                              if (!mounted) return;
                              Navigator.pop(context, PinResult(point, address));
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.heading,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                      ),
                      child: _confirming
                          ? SizedBox(width: 22.w, height: 22.w, child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                          : Text(
                        'Confirm This Location',
                        style: GoogleFonts.outfit(fontSize: 16.sp, fontWeight: FontWeight.w600, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
