import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';
import 'package:rwnaqk_frontend/core/services/geo/native_places_service.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/utils/app_validators.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/app_input_field.dart';
import 'package:rwnaqk_frontend/core/widgets/app_select_field.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/geo_lookup_item.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/geo_providers.dart';

/// نموذج اقتراح مكان للبحث الجغرافي (يدعم Google Places API وGeocoding والأماكن اليمنية)
class _PlaceSuggestion {
  final String title;
  final String subtitle;
  final String? placeId;
  final double? lat;
  final double? lng;
  final String? governorateName;
  final String? districtName;
  final bool isCurrentLocationAction;

  const _PlaceSuggestion({
    required this.title,
    required this.subtitle,
    this.placeId,
    this.lat,
    this.lng,
    this.governorateName,
    this.districtName,
    this.isCurrentLocationAction = false,
  });
}

/// شاشة كاملة راقية لتحديد عنوان التوصيل عبر Google Maps مع تصميم متجاوب بدون أي Overflow
class CustomerAddressEditorScreen extends ConsumerStatefulWidget {
  final ShippingAddress? initialAddress;
  final Future<bool> Function(ShippingAddress address) onSave;

  const CustomerAddressEditorScreen({
    super.key,
    this.initialAddress,
    required this.onSave,
  });

  static Future<void> open(
    BuildContext context, {
    ShippingAddress? initialAddress,
    required Future<bool> Function(ShippingAddress address) onSave,
  }) {
    return Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CustomerAddressEditorScreen(
          initialAddress: initialAddress,
          onSave: onSave,
        ),
      ),
    );
  }

  @override
  ConsumerState<CustomerAddressEditorScreen> createState() =>
      _CustomerAddressEditorScreenState();
}

class _CustomerAddressEditorScreenState
    extends ConsumerState<CustomerAddressEditorScreen>
    with SingleTickerProviderStateMixin {
  // المركز الافتراضي: صنعاء
  static const LatLng _sanaaCenter = LatLng(15.369445, 44.191006);
  static const double _defaultZoom = 15.8;

  // المدن السريعة للانتقال الفوري (قابلة للتوسعة عن بُعد عبر Remote Config)
  static const List<Map<String, dynamic>> _defaultCityPresets = [
    {'name': 'صنعاء', 'lat': 15.369445, 'lng': 44.191006},
    {'name': 'عدن', 'lat': 12.785496, 'lng': 45.018671},
    {'name': 'تعز', 'lat': 13.577545, 'lng': 44.017361},
    {'name': 'الحديدة', 'lat': 14.797814, 'lng': 42.954518},
    {'name': 'إب', 'lat': 13.975854, 'lng': 44.184391},
    {'name': 'المكلا', 'lat': 14.542475, 'lng': 49.124233},
    {'name': 'ذمار', 'lat': 14.550000, 'lng': 44.400000},
    {'name': 'مأرب', 'lat': 15.460000, 'lng': 45.325000},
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

  // قاعدة بيانات بحث محلية فورية للأماكن والأحياء الأكثر طلباً في اليمن
  static const List<_PlaceSuggestion> _popularYemenPlaces = [
    // صنعاء
    _PlaceSuggestion(
      title: 'شارع حدة',
      subtitle: 'صنعاء - حي حدة السكني والتجاري',
      lat: 15.3185,
      lng: 44.1950,
      governorateName: 'أمانة العاصمة',
      districtName: 'الوحدة',
    ),
    _PlaceSuggestion(
      title: 'ميدان السبعين',
      subtitle: 'صنعاء - السبعين وجامع الصالح',
      lat: 15.3280,
      lng: 44.2080,
      governorateName: 'أمانة العاصمة',
      districtName: 'السبعين',
    ),
    _PlaceSuggestion(
      title: 'شارع الستين الجنوبي',
      subtitle: 'صنعاء - فج عطان والستين',
      lat: 15.3350,
      lng: 44.1820,
      governorateName: 'أمانة العاصمة',
      districtName: 'الوحدة',
    ),
    _PlaceSuggestion(
      title: 'شارع الستين الشمالي',
      subtitle: 'صنعاء - شملان ومذبح',
      lat: 15.3850,
      lng: 44.1680,
      governorateName: 'أمانة العاصمة',
      districtName: 'معين',
    ),
    _PlaceSuggestion(
      title: 'شارع القاهرة',
      subtitle: 'صنعاء - حي النهضة وجامعة صنعاء الجديدة',
      lat: 15.3780,
      lng: 44.1880,
      governorateName: 'أمانة العاصمة',
      districtName: 'معين',
    ),
    _PlaceSuggestion(
      title: 'شارع عمان',
      subtitle: 'صنعاء - حي سنان والستين الغربي',
      lat: 15.3300,
      lng: 44.1880,
      governorateName: 'أمانة العاصمة',
      districtName: 'الوحدة',
    ),
    _PlaceSuggestion(
      title: 'ميدان التحرير',
      subtitle: 'صنعاء - التحرير وشارع القصر',
      lat: 15.3550,
      lng: 44.2070,
      governorateName: 'أمانة العاصمة',
      districtName: 'التحرير',
    ),
    _PlaceSuggestion(
      title: 'شارع الزبيري',
      subtitle: 'صنعاء - شارع الزبيري والمركز التجاري',
      lat: 15.3480,
      lng: 44.2010,
      governorateName: 'أمانة العاصمة',
      districtName: 'التحرير',
    ),
    _PlaceSuggestion(
      title: 'حي الصافية',
      subtitle: 'صنعاء - الصافية وجولة المرور',
      lat: 15.3370,
      lng: 44.2180,
      governorateName: 'أمانة العاصمة',
      districtName: 'الصافية',
    ),
    _PlaceSuggestion(
      title: 'الحصبة وجولة الساعة',
      subtitle: 'صنعاء - الحصبة وشارع المطار',
      lat: 15.3850,
      lng: 44.2020,
      governorateName: 'أمانة العاصمة',
      districtName: 'الثورة',
    ),
    _PlaceSuggestion(
      title: 'مدينة الروضة',
      subtitle: 'صنعاء - الروضة ومحيط المطار',
      lat: 15.4400,
      lng: 44.2100,
      governorateName: 'أمانة العاصمة',
      districtName: 'بني الحارث',
    ),

    // عدن
    _PlaceSuggestion(
      title: 'حي المنصورة',
      subtitle: 'عدن - جولة كالتكس وشارع الكثيري',
      lat: 12.8520,
      lng: 44.9850,
      governorateName: 'عدن',
      districtName: 'المنصورة',
    ),
    _PlaceSuggestion(
      title: 'الشيخ عثمان',
      subtitle: 'عدن - سوق الشيخ عثمان والشارع العام',
      lat: 12.8750,
      lng: 44.9980,
      governorateName: 'عدن',
      districtName: 'الشيخ عثمان',
    ),
    _PlaceSuggestion(
      title: 'خور مكسر',
      subtitle: 'عدن - كورنيش ساحل أبين والمطار',
      lat: 12.8120,
      lng: 45.0320,
      governorateName: 'عدن',
      districtName: 'خور مكسر',
    ),
    _PlaceSuggestion(
      title: 'مدينة كريتر',
      subtitle: 'عدن - سوق البلدة القديمة وقلعة صيرة',
      lat: 12.7790,
      lng: 45.0360,
      governorateName: 'عدن',
      districtName: 'صيرة',
    ),
    _PlaceSuggestion(
      title: 'حي المعلا',
      subtitle: 'عدن - الشارع المدرم وميناء المعلا',
      lat: 12.7950,
      lng: 44.9950,
      governorateName: 'عدن',
      districtName: 'المعلا',
    ),
    _PlaceSuggestion(
      title: 'مدينة إنماء السكنية',
      subtitle: 'عدن - الشعب وإنماء',
      lat: 12.8350,
      lng: 44.9450,
      governorateName: 'عدن',
      districtName: 'البريقة',
    ),

    // تعز
    _PlaceSuggestion(
      title: 'شارع جمال عبد الناصر',
      subtitle: 'تعز - وسط المدينة وشارع جمال',
      lat: 13.5780,
      lng: 44.0150,
      governorateName: 'تعز',
      districtName: 'المظفر',
    ),
    _PlaceSuggestion(
      title: 'منطقة الحوبان',
      subtitle: 'تعز - جولة الحوبان والمنطقة الصناعية',
      lat: 13.6250,
      lng: 44.0850,
      governorateName: 'تعز',
      districtName: 'التعزية',
    ),

    // الحديدة
    _PlaceSuggestion(
      title: 'شارع صنعاء بالحديدة',
      subtitle: 'الحديدة - جولة المطاحن وشارع صنعاء',
      lat: 14.7920,
      lng: 42.9650,
      governorateName: 'الحديدة',
      districtName: 'الحوك',
    ),
    _PlaceSuggestion(
      title: 'الكورنيش الساحلي',
      subtitle: 'الحديدة - كورنيش الميناء',
      lat: 14.7980,
      lng: 42.9420,
      governorateName: 'الحديدة',
      districtName: 'الميناء',
    ),

    // إب
    _PlaceSuggestion(
      title: 'حي الظهار والدائري',
      subtitle: 'إب - وسط المدينة والدائري الغربي',
      lat: 13.9780,
      lng: 44.1750,
      governorateName: 'إب',
      districtName: 'الظهار',
    ),
    _PlaceSuggestion(
      title: 'المشنة والمدينة القديمة',
      subtitle: 'إب - المشنة',
      lat: 13.9650,
      lng: 44.1950,
      governorateName: 'إب',
      districtName: 'المشنة',
    ),

    // المكلا
    _PlaceSuggestion(
      title: 'حي الديس',
      subtitle: 'حضرموت - المكلا الغربية والديس',
      lat: 14.5450,
      lng: 49.1350,
      governorateName: 'حضرموت',
      districtName: 'المكلا',
    ),
    _PlaceSuggestion(
      title: 'منطقة فوه السكنية',
      subtitle: 'حضرموت - فوه السكنية والكورنيش',
      lat: 14.5350,
      lng: 49.0950,
      governorateName: 'حضرموت',
      districtName: 'المكلا',
    ),
  ];

  // أجهزة التحكم والحالة
  GoogleMapController? _mapController;
  late LatLng _targetPosition;
  bool _isCameraMoving = false;
  bool _isLocating = false;
  bool _hasLocationPermission = false;
  MapType _currentMapType = MapType.normal;
  Timer? _idleDebounceTimer;
  Timer? _searchDebounceTimer;

  // حالة طي/توسيع كرت تفاصيل العنوان
  bool _isSheetMinimized = false;

  // الرسوم المتحركة لدبوس الخريطة
  late AnimationController _pinAnimController;
  late Animation<double> _pinJumpAnimation;

  // نصوص الإدخال
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _addressCtrl = TextEditingController();
  final TextEditingController _contactNameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  List<_PlaceSuggestion> _filteredSearchPlaces = [];
  bool _isSearching = false;
  bool _isFetchingRemoteSearch = false;

  GeoLookupItem? _selectedGovernorate;
  GeoLookupItem? _selectedDistrict;

  String _selectedLabel = 'المنزل';
  bool _isDefault = false;
  bool _isSubmitting = false;

  static const NativePlacesService _nativePlaces = NativePlacesService();

  @override
  void initState() {
    super.initState();
    final init = widget.initialAddress;
    final initLat = init?.latitude ?? _sanaaCenter.latitude;
    final initLng = init?.longitude ?? _sanaaCenter.longitude;
    _targetPosition = LatLng(initLat, initLng);

    if (init != null) {
      _addressCtrl.text = init.address;
      _contactNameCtrl.text = init.contactName ?? '';
      _phoneCtrl.text = init.phone ?? '';
      _isDefault = init.isDefault;
      if (init.label != null && init.label!.isNotEmpty) {
        _selectedLabel = init.label!;
      }
    }

    _pinAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    );
    _pinJumpAnimation = Tween<double>(begin: 0.0, end: -15.0).animate(
      CurvedAnimation(parent: _pinAnimController, curve: Curves.easeOutCubic),
    );

    _searchCtrl.addListener(_onSearchChanged);
    _searchFocusNode.addListener(() {
      if (_searchFocusNode.hasFocus && _searchCtrl.text.isEmpty) {
        setState(() {
          _isSearching = true;
          _filteredSearchPlaces = [
            const _PlaceSuggestion(
              title: 'تحديد موقعي الحالي بدقة',
              subtitle: 'انقر للالتقاط التلقائي عبر GPS',
              isCurrentLocationAction: true,
            ),
            ..._popularYemenPlaces.take(5),
          ];
        });
      }
    });
  }

  @override
  void dispose() {
    _idleDebounceTimer?.cancel();
    _searchDebounceTimer?.cancel();
    _searchCtrl.dispose();
    _searchFocusNode.dispose();
    _addressCtrl.dispose();
    _contactNameCtrl.dispose();
    _phoneCtrl.dispose();
    _pinAnimController.dispose();
    _mapController?.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    _searchDebounceTimer?.cancel();
    final query = _searchCtrl.text.trim();
    if (query.isEmpty) {
      setState(() {
        _isSearching = _searchFocusNode.hasFocus;
        _filteredSearchPlaces = _searchFocusNode.hasFocus
            ? [
                const _PlaceSuggestion(
                  title: 'تحديد موقعي الحالي بدقة',
                  subtitle: 'انقر للالتقاط التلقائي عبر GPS',
                  isCurrentLocationAction: true,
                ),
                ..._popularYemenPlaces.take(5),
              ]
            : [];
        _isFetchingRemoteSearch = false;
      });
      return;
    }

    // تصفية فورية محلية
    final localMatches = _popularYemenPlaces.where((place) {
      final q = query.toLowerCase();
      return place.title.toLowerCase().contains(q) ||
          place.subtitle.toLowerCase().contains(q) ||
          (place.governorateName != null &&
              place.governorateName!.toLowerCase().contains(q)) ||
          (place.districtName != null &&
              place.districtName!.toLowerCase().contains(q));
    }).toList();

    setState(() {
      _filteredSearchPlaces = localMatches;
      _isSearching = true;
      _isFetchingRemoteSearch = query.length >= 2;
    });

    // طلب بحث حي Google Places (New) مع Debounce 300ms
    if (query.length >= 2) {
      _searchDebounceTimer = Timer(const Duration(milliseconds: 300), () {
        _fetchGooglePlacesSuggestions(query);
      });
    }
  }

  Future<void> _fetchGooglePlacesSuggestions(String query) async {
    try {
      final results = await _nativePlaces.searchPlaces(query);
      final remoteSuggestions = results
          .map(
            (item) => _PlaceSuggestion(
              title: item.title,
              subtitle: item.subtitle,
              placeId: item.placeId,
              lat: item.lat,
              lng: item.lng,
            ),
          )
          .toList(growable: false);

      if (mounted && _isSearching) {
        final combined = <_PlaceSuggestion>[];
        final seen = <String>{};

        for (final item in remoteSuggestions) {
          if (seen.add(item.title.trim().toLowerCase())) {
            combined.add(item);
          }
        }
        for (final item in _filteredSearchPlaces) {
          if (seen.add(item.title.trim().toLowerCase())) {
            combined.add(item);
          }
        }

        setState(() {
          _filteredSearchPlaces = combined;
          _isFetchingRemoteSearch = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isFetchingRemoteSearch = false);
    }
  }

  Future<void> _selectSearchPlace(
    _PlaceSuggestion place,
    List<GeoLookupItem> governorates,
  ) async {
    _searchFocusNode.unfocus();
    FocusScope.of(context).unfocus();

    if (place.isCurrentLocationAction) {
      _searchCtrl.clear();
      setState(() {
        _isSearching = false;
        _filteredSearchPlaces = [];
      });
      _getCurrentLocation();
      return;
    }

    double? targetLat = place.lat;
    double? targetLng = place.lng;

    if ((targetLat == null || targetLng == null) && place.placeId != null) {
      final details = await _nativePlaces.getPlaceDetails(
        placeId: place.placeId!,
        fallbackQuery: '${place.title} ${place.subtitle}',
      );
      if (details != null) {
        targetLat = details.lat;
        targetLng = details.lng;
      }
    }

    if (targetLat != null && targetLng != null) {
      _targetPosition = LatLng(targetLat, targetLng);
      await _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: _targetPosition, zoom: 16.5),
        ),
      );
      _onCameraIdle();
    }

    if (_addressCtrl.text.trim().isEmpty) {
      _addressCtrl.text = '${place.title} - ${place.subtitle}';
    }

    if (governorates.isNotEmpty) {
      final govName = place.governorateName ?? place.subtitle;
      final matchedGov = governorates.where((g) {
        return govName.contains(g.name) || g.name.contains(govName);
      }).firstOrNull;

      if (matchedGov != null) {
        setState(() {
          _selectedGovernorate = matchedGov;
          _selectedDistrict = null;
        });
      }
    }

    _searchCtrl.clear();
    setState(() {
      _isSearching = false;
      _filteredSearchPlaces = [];
      _isFetchingRemoteSearch = false;
    });

    AppToast.success('تم الانتقال إلى ${place.title}', title: 'تحديد الموقع');
  }

  void _onCameraMoveStarted() {
    _idleDebounceTimer?.cancel();
    if (!_isCameraMoving) {
      setState(() => _isCameraMoving = true);
      _pinAnimController.forward();
    }
    _idleDebounceTimer = Timer(const Duration(milliseconds: 350), () {
      _onCameraIdle();
    });
  }

  void _onCameraMove(CameraPosition position) {
    _targetPosition = position.target;
    _idleDebounceTimer?.cancel();
    _idleDebounceTimer = Timer(const Duration(milliseconds: 350), () {
      _onCameraIdle();
    });
  }

  void _onCameraIdle() {
    _idleDebounceTimer?.cancel();
    if (mounted && _isCameraMoving) {
      setState(() => _isCameraMoving = false);
      _pinAnimController.reverse();
    }
  }

  Future<void> _jumpToCity(
    double lat,
    double lng,
    String cityName,
    List<GeoLookupItem> governorates,
  ) async {
    _targetPosition = LatLng(lat, lng);
    await _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: _targetPosition, zoom: 14.5),
      ),
    );

    if (governorates.isNotEmpty) {
      final matchedGov = governorates
          .where((g) => g.name.contains(cityName))
          .firstOrNull;
      if (matchedGov != null) {
        setState(() {
          _selectedGovernorate = matchedGov;
          _selectedDistrict = null;
        });
      }
    }
  }

  Future<void> _getCurrentLocation() async {
    setState(() => _isLocating = true);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        AppToast.warning(
          'يرجى تفعيل خدمة تحديد الموقع (GPS) في هاتفك',
          title: 'خدمة الموقع معطلة',
        );
        setState(() => _isLocating = false);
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
          setState(() => _isLocating = false);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        AppToast.error(
          'إذن الموقع معطل بشكل دائم. يمكنك تفعيله من إعدادات الهاتف.',
          title: 'إذن الموقع',
        );
        setState(() => _isLocating = false);
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      _targetPosition = LatLng(position.latitude, position.longitude);
      _hasLocationPermission = true;
      await _mapController?.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(target: _targetPosition, zoom: 16.5),
        ),
      );
      _onCameraIdle();
      AppToast.success('تم التقاط موقعك الجغرافي بنجاح', title: 'موقعي الحالي');
    } catch (_) {
      AppToast.error(
        'تعذر التقاط موقعك الحالي بدقة، يمكنك تحريك الخريطة لتثبيت الدبوس.',
        title: 'تحديد الموقع',
      );
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _openMapTypeSelector() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          decoration: BoxDecoration(
            color: ctx.card,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            border: Border(top: BorderSide(color: ctx.border)),
          ),
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: ctx.border,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              Text(
                'نوع مظهر الخريطة',
                style: AppTextTheme.cairo(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: ctx.foreground,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'اختر المظهر الأنسب لتحديد مكانك بدقة وسهولة',
                style: AppTextTheme.cairo(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: ctx.mutedForeground,
                ),
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildMapTypeOption(
                    'افتراضي',
                    MapType.normal,
                    Icons.map_rounded,
                  ),
                  _buildMapTypeOption(
                    'قمر صناعي',
                    MapType.satellite,
                    Icons.satellite_alt_rounded,
                  ),
                  _buildMapTypeOption(
                    'هجين',
                    MapType.hybrid,
                    Icons.layers_rounded,
                  ),
                  _buildMapTypeOption(
                    'تضاريس',
                    MapType.terrain,
                    Icons.terrain_rounded,
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMapTypeOption(String title, MapType type, IconData icon) {
    final isSelected = _currentMapType == type;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () {
        setState(() => _currentMapType = type);
        Navigator.of(context).pop();
      },
      child: Container(
        width: 72,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected
              ? context.primary.withValues(alpha: 0.12)
              : context.muted,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? context.primary : context.border,
            width: isSelected ? 1.5 : 1.0,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 24,
              color: isSelected ? context.primary : context.mutedForeground,
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: AppTextTheme.cairo(
                fontSize: 10.5,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color: isSelected ? context.primary : context.foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_selectedGovernorate == null &&
        widget.initialAddress?.governorateId == null) {
      if (_isSheetMinimized) {
        setState(() => _isSheetMinimized = false);
      }
      AppToast.warning('يرجى اختيار المحافظة', title: 'بيانات ناقصة');
      return;
    }

    final addressText = _addressCtrl.text.trim();
    if (addressText.isEmpty) {
      if (_isSheetMinimized) {
        setState(() => _isSheetMinimized = false);
      }
      AppToast.warning(
        'يرجى إدخال تفاصيل العنوان (الشارع والحي وأقرب معلم بارز)',
        title: 'بيانات ناقصة',
      );
      return;
    }

    final phoneText = _phoneCtrl.text.trim();
    if (phoneText.isNotEmpty) {
      final phoneError = AppValidators.yemenPhone(phoneText);
      if (phoneError != null) {
        if (_isSheetMinimized) {
          setState(() => _isSheetMinimized = false);
        }
        AppToast.warning(phoneError, title: 'رقم الهاتف غير صالح');
        return;
      }
    }

    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);

    final govName =
        _selectedGovernorate?.name ?? widget.initialAddress?.city ?? 'صنعاء';
    final distName =
        _selectedDistrict?.name ?? widget.initialAddress?.postcode ?? '';

    final createdAddress = ShippingAddress(
      id: widget.initialAddress?.id ?? '',
      country: 'اليمن',
      address: addressText,
      city: govName,
      postcode: distName,
      governorateId:
          _selectedGovernorate?.id ?? widget.initialAddress?.governorateId,
      districtId: null,
      latitude: _targetPosition.latitude,
      longitude: _targetPosition.longitude,
      contactName: _contactNameCtrl.text.trim().isNotEmpty
          ? _contactNameCtrl.text.trim()
          : null,
      phone: phoneText.isNotEmpty ? phoneText : null,
      label: _selectedLabel,
      isDefault: _isDefault,
    );

    try {
      final success = await widget.onSave(createdAddress);
      if (success && mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      // الاحتفاظ بالبيانات المدخلة
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isEditing = widget.initialAddress != null;
    final mediaQuery = MediaQuery.of(context);
    final bottomInset = mediaQuery.viewInsets.bottom;
    final screenHeight = mediaQuery.size.height;
    final bottomSafeArea = mediaQuery.padding.bottom;

    final yemenLookupAsync = ref.watch(yemenGovernoratesProvider);
    final List<GeoLookupItem> governorates = yemenLookupAsync.when(
      data: (lookup) => lookup?.governorates ?? const [],
      loading: () => const [],
      error: (_, _) => const [],
    );

    if (_selectedGovernorate == null &&
        widget.initialAddress != null &&
        governorates.isNotEmpty) {
      final initGovId = widget.initialAddress!.governorateId;
      final initCity = widget.initialAddress!.city;
      _selectedGovernorate = governorates.where((g) {
        if (initGovId != null && g.id == initGovId) return true;
        return g.name == initCity;
      }).firstOrNull;
    }

    final selectedGovId = _selectedGovernorate?.id;
    final districtsAsync = ref.watch(geoDistrictsProvider(selectedGovId));
    final List<GeoLookupItem> districts = districtsAsync.when(
      data: (list) => list,
      loading: () => const [],
      error: (_, _) => const [],
    );

    if (_selectedDistrict == null &&
        widget.initialAddress != null &&
        districts.isNotEmpty) {
      final initDistId = widget.initialAddress!.districtId;
      final initPostcode = widget.initialAddress!.postcode;
      _selectedDistrict = districts.where((d) {
        if (initDistId != null && d.id == initDistId) return true;
        return d.name == initPostcode;
      }).firstOrNull;
    }

    // حساب الأبعاد المتجاوبة للمنطقة المرئية من الخريطة
    final double topAreaHeight = mediaQuery.padding.top + 88.0;
    final double expandedSheetHeight = 405.0 + bottomSafeArea;
    final double bottomAreaHeight = _isSheetMinimized
        ? (76.0 + bottomSafeArea)
        : (expandedSheetHeight + (bottomInset > 0 ? bottomInset : 0.0));

    // حساب مركز الخريطة المرئي الحر (فوق الكرت وأسفل شريط البحث) حتى لا يُحجب الدبوس أبداً
    final double visibleMapHeight =
        screenHeight - topAreaHeight - bottomAreaHeight;
    final double pinCenterY = topAreaHeight + (visibleMapHeight / 2);

    return Scaffold(
      backgroundColor: context.background,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          // 1. خريطة Google Maps التفاعلية بالكامل مع هوامش ديناميكية مطابقة للمساحة الحرة
          Positioned.fill(
            child: GoogleMap(
              padding: EdgeInsets.only(
                top: topAreaHeight,
                bottom: bottomAreaHeight,
              ),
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
              myLocationEnabled: _hasLocationPermission,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              compassEnabled: true,
              mapToolbarEnabled: false,
              tiltGesturesEnabled: false,
            ),
          ),

          // 2. الدبوس المركزي التفاعلي في منتصف المساحة المكشوفة من الخريطة (لا يغطيه الكرت أبداً)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutCubic,
            top: pinCenterY - 70.0,
            left: 0,
            right: 0,
            child: Center(
              child: AnimatedBuilder(
                animation: _pinJumpAnimation,
                builder: (context, child) {
                  return Transform.translate(
                    offset: Offset(0, _pinJumpAnimation.value),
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
                        color: _isCameraMoving ? context.card : context.primary,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _isCameraMoving
                              ? context.border
                              : Colors.transparent,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!_isCameraMoving) ...[
                            Icon(
                              Icons.check_circle_rounded,
                              size: 12,
                              color: context.primaryForeground,
                            ),
                            const SizedBox(width: 4),
                          ],
                          Text(
                            _isCameraMoving
                                ? 'حرّك لتثبيت الدبوس...'
                                : 'موقع التوصيل',
                            style: AppTextTheme.cairo(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _isCameraMoving
                                  ? context.foreground
                                  : context.primaryForeground,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 2),
                    Icon(
                      Icons.location_on_rounded,
                      size: 42,
                      color: context.primary,
                    ),
                    Container(
                      width: 10,
                      height: 3.5,
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 3. الشريط العلوي العائم: حقل البحث الراقي + قائمة الاقتراحات + المدن
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // شريط البحث المودرن
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: context.card.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(color: context.border),
                      ),
                      child: Row(
                        children: [
                          // زر الرجوع
                          IconButton(
                            icon: const Icon(
                              Icons.arrow_forward_rounded,
                              size: 20,
                            ),
                            color: context.foreground,
                            tooltip: 'رجوع',
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          Expanded(
                            child: TextField(
                              controller: _searchCtrl,
                              focusNode: _searchFocusNode,
                              style: AppTextTheme.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: context.foreground,
                              ),
                              decoration: InputDecoration(
                                hintText: 'ابحث عن شارع، حي، أو معلم...',
                                hintStyle: AppTextTheme.cairo(
                                  fontSize: 11.5,
                                  color: context.mutedForeground,
                                ),
                                border: InputBorder.none,
                                isDense: true,
                                prefixIcon: _isFetchingRemoteSearch
                                    ? Container(
                                        width: 16,
                                        height: 16,
                                        padding: const EdgeInsets.all(10),
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: context.primary,
                                        ),
                                      )
                                    : Icon(
                                        Icons.search_rounded,
                                        color: context.primary,
                                        size: 21,
                                      ),
                                prefixIconConstraints: const BoxConstraints(
                                  minWidth: 34,
                                  minHeight: 34,
                                ),
                                suffixIcon: _searchCtrl.text.isNotEmpty
                                    ? IconButton(
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 17,
                                        ),
                                        color: context.mutedForeground,
                                        onPressed: () {
                                          _searchCtrl.clear();
                                          _searchFocusNode.unfocus();
                                        },
                                      )
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // قائمة اقتراحات البحث الحية على نمط Google Maps
                    if (_isSearching && _filteredSearchPlaces.isNotEmpty)
                      Container(
                        margin: const EdgeInsets.only(top: 6),
                        constraints: BoxConstraints(
                          maxHeight: (screenHeight * 0.40).clamp(180.0, 280.0),
                        ),
                        decoration: BoxDecoration(
                          color: context.card.withValues(alpha: 0.98),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: context.border),
                        ),
                        child: Material(
                          type: MaterialType.transparency,
                          borderRadius: BorderRadius.circular(16),
                          clipBehavior: Clip.antiAlias,
                          child: ListView.separated(
                            shrinkWrap: true,
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            itemCount: _filteredSearchPlaces.length,
                            separatorBuilder: (_, _) => Divider(
                              height: 1,
                              color: context.border.withValues(alpha: 0.5),
                            ),
                            itemBuilder: (context, index) {
                              final place = _filteredSearchPlaces[index];
                              final isGpsAction = place.isCurrentLocationAction;

                              return ListTile(
                                dense: true,
                                visualDensity: VisualDensity.compact,
                                leading: Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color:
                                        (isGpsAction
                                                ? context.success
                                                : context.primary)
                                            .withValues(alpha: 0.12),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    isGpsAction
                                        ? Icons.my_location_rounded
                                        : Icons.location_on_rounded,
                                    color: isGpsAction
                                        ? context.success
                                        : context.primary,
                                    size: 16,
                                  ),
                                ),
                                title: Text(
                                  place.title,
                                  style: AppTextTheme.cairo(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: isGpsAction
                                        ? context.success
                                        : context.foreground,
                                  ),
                                ),
                                subtitle: Text(
                                  place.subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextTheme.cairo(
                                    fontSize: 10,
                                    color: context.mutedForeground,
                                  ),
                                ),
                                trailing: Icon(
                                  isGpsAction
                                      ? Icons.gps_fixed_rounded
                                      : Icons.north_west_rounded,
                                  size: 15,
                                  color: context.mutedForeground,
                                ),
                                onTap: () =>
                                    _selectSearchPlace(place, governorates),
                              );
                            },
                          ),
                        ),
                      ),

                    // شريط المدن السريعة (يظهر فقط عند عدم البحث)
                    if (!_isSearching) ...[
                      const SizedBox(height: 6),
                      SizedBox(
                        height: 32,
                        child: ListView.builder(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: _cityPresets.length,
                          itemBuilder: (context, index) {
                            final city = _cityPresets[index];
                            return Padding(
                              padding: const EdgeInsets.only(left: 6),
                              child: ActionChip(
                                label: Text(city['name'] as String),
                                avatar: Icon(
                                  Icons.location_city_rounded,
                                  size: 13,
                                  color: context.primary,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                                visualDensity: VisualDensity.compact,
                                backgroundColor: context.card.withValues(
                                  alpha: 0.94,
                                ),
                                labelStyle: AppTextTheme.cairo(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  color: context.foreground,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                  side: BorderSide(color: context.border),
                                ),
                                onPressed: () {
                                  _jumpToCity(
                                    (city['lat'] as num).toDouble(),
                                    (city['lng'] as num).toDouble(),
                                    city['name'] as String,
                                    governorates,
                                  );
                                },
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // 4. عناصر التحكم السفلية (أزرار الخريطة ترتفع وتنزل تلقائياً وبشكل ميكانيكي مع الكرت)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedPadding(
              duration: const Duration(milliseconds: 200),
              padding: EdgeInsets.only(bottom: bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // شريط الأزرار العائمة فوق الكرت مباشرة (موزعة على اليمين واليسار)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        // الجهة اليسرى: مظهر ونوع الخريطة + موقعي الحالي (GPS)
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _buildMiniActionButton(
                              icon: Icons.layers_rounded,
                              iconSize: 19,
                              buttonSize: 38,
                              isDark: isDark,
                              onPressed: _openMapTypeSelector,
                              tooltip: 'نوع الخريطة',
                            ),
                            const SizedBox(height: 8),
                            _buildMiniActionButton(
                              icon: Icons.my_location_rounded,
                              iconSize: 20,
                              buttonSize: 42,
                              isDark: isDark,
                              isLoading: _isLocating,
                              onPressed: _isLocating
                                  ? null
                                  : _getCurrentLocation,
                              tooltip: 'موقعي الحالي',
                            ),
                          ],
                        ),
                        // الجهة اليمنى: كبسولة التكبير والتصغير (+ / -)
                        Container(
                          decoration: BoxDecoration(
                            color: context.card.withValues(alpha: 0.96),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: context.border),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              _buildZoomButton(
                                icon: Icons.add_rounded,
                                tooltip: 'تكبير الخريطة',
                                isDark: isDark,
                                onTap: () => _mapController?.animateCamera(
                                  CameraUpdate.zoomIn(),
                                ),
                              ),
                              Container(
                                width: 24,
                                height: 1,
                                color: context.border,
                              ),
                              _buildZoomButton(
                                icon: Icons.remove_rounded,
                                tooltip: 'تصغير الخريطة',
                                isDark: isDark,
                                onTap: () => _mapController?.animateCamera(
                                  CameraUpdate.zoomOut(),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  // الكرت السفلي التفاعلي
                  _isSheetMinimized
                      ? _buildMinimizedDock(context, bottomSafeArea)
                      : _buildExpandedCard(
                          context,
                          governorates: governorates,
                          districts: districts,
                          isEditing: isEditing,
                        ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// زر تحكم مصغر وعصري للخريطة (حجم 40x40 بديل مدمج وأنيق لـ FAB)
  Widget _buildMiniActionButton({
    required IconData icon,
    required double iconSize,
    required double buttonSize,
    required bool isDark,
    required VoidCallback? onPressed,
    required String tooltip,
    bool isLoading = false,
  }) {
    return Container(
      width: buttonSize,
      height: buttonSize,
      decoration: BoxDecoration(
        color: context.card.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(buttonSize / 2),
        border: Border.all(color: context.border),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(buttonSize / 2),
          onTap: onPressed,
          child: Center(
            child: isLoading
                ? SizedBox(
                    width: iconSize,
                    height: iconSize,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.primary,
                    ),
                  )
                : Icon(icon, size: iconSize, color: context.primary),
          ),
        ),
      ),
    );
  }

  /// زر مصغر للتكبير والتصغير داخل الكبسولة
  Widget _buildZoomButton({
    required IconData icon,
    required String tooltip,
    required bool isDark,
    required VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Container(
            width: 36,
            height: 34,
            alignment: Alignment.center,
            child: Icon(icon, size: 19, color: context.primary),
          ),
        ),
      ),
    );
  }

  /// كرت وبند تعيين كعنوان افتراضي بتصميم عصري وواضح تماماً
  Widget _buildDefaultAddressTile(BuildContext context, bool isDark) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _isDefault = !_isDefault),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: _isDefault
              ? context.primary.withValues(alpha: 0.10)
              : context.muted.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _isDefault
                ? context.primary.withValues(alpha: 0.45)
                : context.border,
            width: 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: _isDefault ? context.primary : context.muted,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.star_rounded,
                size: 16,
                color: _isDefault
                    ? context.primaryForeground
                    : context.mutedForeground,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'تعيين كعنوان افتراضي رئيسي',
                    style: AppTextTheme.cairo(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _isDefault ? context.primary : context.foreground,
                    ),
                  ),
                  Text(
                    'يتم اختياره تلقائياً لتوصيل طلباتك القادمة',
                    style: AppTextTheme.cairo(
                      fontSize: 10,
                      fontWeight: FontWeight.w500,
                      color: context.mutedForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            // مفتاح تحويل عالي التباين وواضح تماماً
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              curve: Curves.easeInOut,
              width: 46,
              height: 26,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(13),
                color: _isDefault ? context.primary : context.border,
              ),
              child: AnimatedAlign(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeInOut,
                alignment: _isDefault
                    ? Alignment.centerLeft
                    : Alignment.centerRight,
                child: Container(
                  width: 21,
                  height: 21,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: _isDefault
                        ? context.primaryForeground
                        : context.card,
                  ),
                  child: Icon(
                    _isDefault ? Icons.check_rounded : Icons.close_rounded,
                    size: 12,
                    color: _isDefault
                        ? context.primary
                        : context.mutedForeground,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _toggleSheet(bool minimize) {
    if (_isSheetMinimized == minimize) return;
    setState(() => _isSheetMinimized = minimize);
    Future.delayed(const Duration(milliseconds: 280), () {
      if (mounted) {
        _mapController?.animateCamera(CameraUpdate.newLatLng(_targetPosition));
      }
    });
  }

  /// الدوك السفلي المصغر (بدون أي ارتفاع ثابت - متجاوب طبيعياً مع SafeArea وبدون أي Overflow)
  Widget _buildMinimizedDock(BuildContext context, double bottomSafeArea) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _toggleSheet(false),
      onVerticalDragEnd: (details) {
        if (details.primaryVelocity != null && details.primaryVelocity! < 0) {
          _toggleSheet(false);
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: context.border)),
        ),
        padding: EdgeInsets.fromLTRB(16, 8, 16, 10 + bottomSafeArea),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // مقبض سحب صغير
            Container(
              width: 36,
              height: 4,
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: context.border,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: context.muted,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.edit_location_alt_rounded,
                    color: context.primary,
                    size: 19,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _addressCtrl.text.isNotEmpty
                            ? _addressCtrl.text
                            : 'عنوان التوصيل محدد بالدبوس',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextTheme.cairo(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: context.foreground,
                        ),
                      ),
                      Text(
                        'اضغط هنا لإكمال وحفظ تفاصيل العنوان',
                        style: AppTextTheme.cairo(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: context.mutedForeground,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // زر التوسيع المصغر
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: context.primary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'إكمال',
                        style: AppTextTheme.cairo(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: context.primaryForeground,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Icon(
                        Icons.keyboard_arrow_up_rounded,
                        color: context.primaryForeground,
                        size: 16,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// الكرت الموسع لإدخال البيانات - يعرض المحتوى كاملاً دفعة واحدة وبدون أي سكرول
  Widget _buildExpandedCard(
    BuildContext context, {
    required List<GeoLookupItem> governorates,
    required List<GeoLookupItem> districts,
    required bool isEditing,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: context.border)),
      ),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.72,
          ),
          child: SingleChildScrollView(
            physics: const ClampingScrollPhysics(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // مقبض السحب (يدعم السحب للأسفل للتصغير السريع)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => _toggleSheet(true),
                    onVerticalDragEnd: (details) {
                      if (details.primaryVelocity != null &&
                          details.primaryVelocity! > 0) {
                        _toggleSheet(true);
                      }
                    },
                    child: Center(
                      child: Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: context.border,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),

                  // الترويسة مع زر التصغير وشارة الموقع المحدد
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEditing
                                ? 'تعديل عنوان التوصيل'
                                : 'إضافة عنوان توصيل جديد',
                            style: AppTextTheme.cairo(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: context.foreground,
                            ),
                          ),
                          Text(
                            'الموقع محدد بالدبوس، أدخل تفاصيل العنوان',
                            style: AppTextTheme.cairo(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: context.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: context.success.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: context.success.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 12,
                                  color: context.success,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  'الموقع محدد',
                                  style: AppTextTheme.cairo(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: context.success,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 4),
                          IconButton(
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              size: 22,
                            ),
                            color: context.mutedForeground,
                            tooltip: 'تصغير لرؤية الخريطة كاملة',
                            onPressed: () => _toggleSheet(true),
                          ),
                        ],
                      ),
                    ],
                  ),

                  const SizedBox(height: 10),

                  // 1. المحافظة والمديرية
                  Row(
                    children: [
                      Expanded(
                        child: AppSelectField<GeoLookupItem>(
                          label: 'المحافظة',
                          hint: 'اختر المحافظة',
                          value: _selectedGovernorate,
                          items: governorates,
                          prefixIcon: Icons.location_city_rounded,
                          itemLabel: (item) => item.name,
                          onChanged: (val) {
                            setState(() {
                              _selectedGovernorate = val;
                              _selectedDistrict = null;
                            });
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // 2. تفاصيل الشارع والحي
                  AppInputField(
                    controller: _addressCtrl,
                    label: 'تفاصيل العنوان / الشارع',
                    hint:
                        'مثال: شارع الستين، عمارة النور، جوار بنك اليمن الدولي',
                    prefixIcon: Icons.edit_road_rounded,
                    maxLines: 2,
                  ),

                  const SizedBox(height: 10),

                  // 3. رقم الهاتف الاختياري للتواصل عند الوصول
                  AppInputField(
                    controller: _phoneCtrl,
                    label: 'رقم الهاتف للتواصل عند الوصول (اختياري)',
                    hint: 'مثال: 777123456',
                    prefixIcon: Icons.phone_outlined,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.done,
                  ),

                  const SizedBox(height: 10),

                  // 4. تعيين كعنوان افتراضي رئيسي (تصميم عالي التباين وواضح تماماً)
                  _buildDefaultAddressTile(context, isDark),

                  const SizedBox(height: 12),

                  // 5. زر حفظ واعتماد العنوان
                  AppButton(
                    text: isEditing
                        ? 'تحديث العنوان'
                        : 'حفظ واعتماد عنوان التوصيل',
                    isLoading: _isSubmitting,
                    icon: Icons.check_circle_rounded,
                    onPressed: _submit,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
