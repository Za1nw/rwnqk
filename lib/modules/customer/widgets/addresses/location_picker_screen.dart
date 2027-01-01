import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/addresses/location_settings_sheet.dart';

/// نتيجة اختيار الموقع من الخريطة
class LocationPickerResult {
  final double latitude;
  final double longitude;
  final String? addressHint;

  const LocationPickerResult({
    required this.latitude,
    required this.longitude,
    this.addressHint,
  });
}

/// شاشة اختيار وتحديد موقع التوصيل عبر خرائط جوجل [LocationPickerScreen]
class LocationPickerScreen extends StatefulWidget {
  final double? initialLat;
  final double? initialLng;
  final String? initialCity;

  const LocationPickerScreen({
    super.key,
    this.initialLat,
    this.initialLng,
    this.initialCity,
  });

  static Future<LocationPickerResult?> open(
    BuildContext context, {
    double? initialLat,
    double? initialLng,
    String? initialCity,
  }) {
    return Navigator.of(context).push<LocationPickerResult>(
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialLat: initialLat,
          initialLng: initialLng,
          initialCity: initialCity,
        ),
      ),
    );
  }

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  // المركز الافتراضي: صنعاء (15.369445, 44.191006)
  static const LatLng _sanaaCenter = LatLng(15.369445, 44.191006);
  static const double _defaultZoom = 15.0;

  // المدن السريعة للانتقال الفوري (تتحدث ديناميكياً عبر Remote Config مع احتياطي محلي)
  static const List<Map<String, dynamic>> _defaultCityPresets = [
    {'name': 'صنعاء', 'lat': 15.369445, 'lng': 44.191006},
    {'name': 'عدن', 'lat': 12.785496, 'lng': 45.018671},
    {'name': 'تعز', 'lat': 13.577545, 'lng': 44.017361},
    {'name': 'الحديدة', 'lat': 14.797814, 'lng': 42.954518},
    {'name': 'إب', 'lat': 13.975854, 'lng': 44.184391},
    {'name': 'المكلا', 'lat': 14.542475, 'lng': 49.124233},
  ];

  List<Map<String, dynamic>> get _cityPresets {
    final custom =
        FirebaseRemoteConfigService.instance.current.customCityPresets;
    if (custom.isEmpty) return _defaultCityPresets;
    return custom
        .map(
          (c) => <String, dynamic>{'name': c.name, 'lat': c.lat, 'lng': c.lng},
        )
        .toList(growable: false);
  }

  GoogleMapController? _mapController;
  late LatLng _targetPosition;
  bool _isCameraMoving = false;
  bool _isLocating = false;
  bool _retryLocationOnResume = false;
  MapType _currentMapType = MapType.normal;
  Timer? _idleDebounceTimer;

  late AnimationController _pinAnimController;
  late Animation<double> _pinJumpAnimation;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final initLat = widget.initialLat ?? _sanaaCenter.latitude;
    final initLng = widget.initialLng ?? _sanaaCenter.longitude;
    _targetPosition = LatLng(initLat, initLng);

    _pinAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _pinJumpAnimation = Tween<double>(begin: 0.0, end: -14.0).animate(
      CurvedAnimation(parent: _pinAnimController, curve: Curves.easeOutCubic),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _idleDebounceTimer?.cancel();
    _pinAnimController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  void _onCameraMoveStarted() {
    _idleDebounceTimer?.cancel();
    if (!_isCameraMoving) {
      setState(() {
        _isCameraMoving = true;
      });
      _pinAnimController.forward();
    }
    // مؤقت أمان لإعادة تعيين الحركة تلقائياً بعد 400ms في حال تعليق الـ Idle
    _idleDebounceTimer = Timer(const Duration(milliseconds: 400), () {
      _onCameraIdle();
    });
  }

  void _onCameraMove(CameraPosition position) {
    _targetPosition = position.target;
    _idleDebounceTimer?.cancel();
    _idleDebounceTimer = Timer(const Duration(milliseconds: 400), () {
      _onCameraIdle();
    });
  }

  void _onCameraIdle() {
    _idleDebounceTimer?.cancel();
    if (mounted && _isCameraMoving) {
      setState(() {
        _isCameraMoving = false;
      });
      _pinAnimController.reverse();
    }
  }

  Future<void> _jumpToCity(double lat, double lng) async {
    _targetPosition = LatLng(lat, lng);
    await _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: _targetPosition, zoom: 14.5),
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _retryLocationOnResume) {
      _retryLocationOnResume = false;
      unawaited(_retryLocationIfEnabled());
    }
  }

  Future<void> _retryLocationIfEnabled() async {
    if (!mounted || _isLocating) return;
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled || !mounted) return;
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.deniedForever || !mounted) return;
    await _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    if (_isLocating) return;
    setState(() => _isLocating = true);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) setState(() => _isLocating = false);
        if (!mounted) return;
        final openSettings = await showLocationSettingsSheet(
          context,
          issue: LocationIssueType.serviceDisabled,
        );
        if (openSettings) {
          _retryLocationOnResume = true;
          await Geolocator.openLocationSettings();
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          AppToast.warning(
            'تم رفض إذن الوصول إلى الموقع الجغرافي',
            title: 'إذن الموقع',
          );
          if (mounted) setState(() => _isLocating = false);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        if (mounted) setState(() => _isLocating = false);
        if (!mounted) return;
        final openSettings = await showLocationSettingsSheet(
          context,
          issue: LocationIssueType.permissionDeniedForever,
        );
        if (openSettings) {
          _retryLocationOnResume = true;
          await Geolocator.openAppSettings();
        }
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      _targetPosition = LatLng(position.latitude, position.longitude);
      await _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: _targetPosition, zoom: 16.5),
        ),
      );
    } catch (_) {
      AppToast.error(
        'تعذر التقاط موقعك الجغرافي الحالي بدقة، يمكنك تحديد موقعك يدوياً على الخريطة.',
        title: 'تحديد الموقع',
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _confirmSelection() {
    Navigator.of(context).pop(
      LocationPickerResult(
        latitude: _targetPosition.latitude,
        longitude: _targetPosition.longitude,
      ),
    );
  }

  void _openMapTypeSelector() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E1E24) : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.grey.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Text(
                'نوع مظهر الخريطة',
                style: AppTextTheme.cairo(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'اختر المظهر الأنسب لتحديد مكانك بدقة وسهولة',
                style: AppTextTheme.cairo(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondaryLight,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildMapTypeOption(
                    title: 'افتراضي',
                    type: MapType.normal,
                    icon: Icons.map_rounded,
                  ),
                  _buildMapTypeOption(
                    title: 'قمر صناعي',
                    type: MapType.satellite,
                    icon: Icons.satellite_alt_rounded,
                  ),
                  _buildMapTypeOption(
                    title: 'هجين وشوارع',
                    type: MapType.hybrid,
                    icon: Icons.layers_rounded,
                  ),
                  _buildMapTypeOption(
                    title: 'تضاريس',
                    type: MapType.terrain,
                    icon: Icons.terrain_rounded,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMapTypeOption({
    required String title,
    required MapType type,
    required IconData icon,
  }) {
    final isSelected = _currentMapType == type;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        setState(() => _currentMapType = type);
        Navigator.of(context).pop();
      },
      child: Container(
        width: 76,
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.primary.withValues(alpha: 0.12)
              : (isDark
                    ? Colors.white.withValues(alpha: 0.05)
                    : Colors.grey.withValues(alpha: 0.08)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? AppColors.primary : Colors.transparent,
            width: 2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 26,
              color: isSelected
                  ? AppColors.primary
                  : (isDark ? Colors.white70 : Colors.black54),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: AppTextTheme.cairo(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected
                    ? AppColors.primary
                    : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: context.background,
      body: Stack(
        children: [
          // 1. خريطة جوجل التفاعلية
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _targetPosition,
                zoom: _defaultZoom,
              ),
              mapType: _currentMapType,
              onMapCreated: (controller) {
                _mapController = controller;
              },
              onTap: (point) {
                _targetPosition = point;
                _mapController?.animateCamera(CameraUpdate.newLatLng(point));
                _onCameraIdle();
              },
              onCameraMoveStarted: _onCameraMoveStarted,
              onCameraMove: _onCameraMove,
              onCameraIdle: _onCameraIdle,
              myLocationEnabled: false,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              compassEnabled: true,
              mapToolbarEnabled: false,
              tiltGesturesEnabled: false,
            ),
          ),

          // 2. الدبوس المركزي الثابت فوق الخريطة (Center Pin Marker)
          Center(
            child: AnimatedBuilder(
              animation: _pinJumpAnimation,
              builder: (context, child) {
                return Transform.translate(
                  offset: Offset(0, _pinJumpAnimation.value - 24),
                  child: child,
                );
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Text(
                      _isCameraMoving ? 'جاري التحديد...' : 'موقع التوصيل',
                      style: AppTextTheme.cairo(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.location_on_rounded,
                    size: 46,
                    color: AppColors.primary,
                  ),
                  Container(
                    width: 10,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.25),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 3. الترويسة العلوية وأزرار الانتقال السريع للمدن
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  // شريط العنوان وزر الرجوع
                  Row(
                    children: [
                      _CircleGlassButton(
                        icon: Icons.arrow_back_rounded,
                        tooltip: 'رجوع',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: (isDark ? context.card : Colors.white)
                                .withValues(alpha: 0.94),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'تحديد موقع التوصيل',
                                style: AppTextTheme.cairo(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: context.foreground,
                                ),
                              ),
                              Text(
                                'حرّك الخريطة لوضع الدبوس على منزلك أو مكانك بدقة',
                                style: AppTextTheme.cairo(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w500,
                                  color: AppColors.textSecondaryLight,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // شرائح الانتقال السريع للمدن اليمنية
                  SizedBox(
                    height: 36,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      itemCount: _cityPresets.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) {
                        final city = _cityPresets[index];
                        return ActionChip(
                          avatar: const Icon(
                            Icons.location_city_rounded,
                            size: 14,
                            color: AppColors.primary,
                          ),
                          label: Text(
                            city['name'] as String,
                            style: AppTextTheme.cairo(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: context.foreground,
                            ),
                          ),
                          backgroundColor:
                              (isDark ? context.card : Colors.white).withValues(
                                alpha: 0.92,
                              ),
                          elevation: 2,
                          shadowColor: Colors.black.withValues(alpha: 0.08),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                            side: BorderSide(
                              color: context.border.withValues(alpha: 0.4),
                            ),
                          ),
                          onPressed: () {
                            _jumpToCity(
                              (city['lat'] as num).toDouble(),
                              (city['lng'] as num).toDouble(),
                            );
                          },
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 4. أزرار التحكم الجانبية (نوع ومظهر الخريطة، وزر موقعي الحالي GPS)
          Positioned(
            bottom: 160,
            left: 16,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // زر تغيير نوع الخريطة (قمر صناعي / هجين / تضاريس / عادي)
                FloatingActionButton.small(
                  heroTag: 'fab_map_type',
                  backgroundColor: isDark ? context.card : Colors.white,
                  foregroundColor: AppColors.primary,
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                  onPressed: _openMapTypeSelector,
                  child: const Icon(Icons.layers_rounded, size: 22),
                ),
                const SizedBox(height: 10),
                // زر تحديد الموقع الجغرافي الحالي (GPS)
                FloatingActionButton(
                  heroTag: 'fab_my_location',
                  backgroundColor: isDark ? context.card : Colors.white,
                  foregroundColor: AppColors.primary,
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  onPressed: _isLocating ? null : _getCurrentLocation,
                  child: _isLocating
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: AppColors.primary,
                          ),
                        )
                      : const Icon(Icons.my_location_rounded, size: 24),
                ),
              ],
            ),
          ),

          // 5. البطاقة السفلية لتأكيد الموقع
          Positioned(
            left: 16,
            right: 16,
            bottom: 20,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: (isDark ? context.card : Colors.white).withValues(
                  alpha: 0.97,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.pin_drop_rounded,
                          color: AppColors.primary,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isCameraMoving
                                  ? 'جاري ضبط موقع التوصيل...'
                                  : 'موقع التوصيل المحدد',
                              style: AppTextTheme.cairo(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: context.foreground,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              _isCameraMoving ? 'اترك الخريطة لتثبيت الموقع' : 'حرّك الخريطة وضع الدبوس على باب منزلك أو عنوانك بدقة',
                              style: AppTextTheme.cairo(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondaryLight,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      elevation: 2,
                    ),
                    onPressed: _confirmSelection,
                    icon: const Icon(Icons.check_circle_rounded, size: 20),
                    label: Text(
                      'تأكيد موقع التوصيل',
                      style: AppTextTheme.cairo(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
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

class _CircleGlassButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _CircleGlassButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: (isDark ? context.card : Colors.white).withValues(alpha: 0.94),
        shape: const CircleBorder(),
        elevation: 3,
        shadowColor: Colors.black.withValues(alpha: 0.1),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Icon(icon, size: 22, color: context.foreground),
          ),
        ),
      ),
    );
  }
}
