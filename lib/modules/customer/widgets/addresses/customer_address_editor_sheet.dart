import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rwnaqk_frontend/core/constants/app_colors.dart';
import 'package:rwnaqk_frontend/core/services/firebase/firebase_remote_config_service.dart';
import 'package:rwnaqk_frontend/core/theme/app_text_theme.dart';
import 'package:rwnaqk_frontend/core/widgets/app_button.dart';
import 'package:rwnaqk_frontend/core/widgets/app_input_field.dart';
import 'package:rwnaqk_frontend/core/widgets/app_select_field.dart';
import 'package:rwnaqk_frontend/core/widgets/feedback/app_toast.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/geo_lookup_item.dart';
import 'package:rwnaqk_frontend/modules/customer/data/models/shipping_address.dart';
import 'package:rwnaqk_frontend/modules/customer/providers/geo_providers.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/addresses/location_picker_screen.dart';
import 'package:rwnaqk_frontend/modules/customer/widgets/addresses/customer_address_editor_screen.dart';

/// نافذة متكاملة لإنشاء وتعديل عنوان التوصيل مع الخريطة والتقسيم الإداري [CustomerAddressEditorSheet]
class CustomerAddressEditorSheet extends ConsumerStatefulWidget {
  final ShippingAddress? initialAddress;
  final Future<bool> Function(ShippingAddress address) onSave;

  const CustomerAddressEditorSheet({
    super.key,
    this.initialAddress,
    required this.onSave,
  });

  static Future<void> show(
    BuildContext context, {
    ShippingAddress? initialAddress,
    required Future<bool> Function(ShippingAddress address) onSave,
  }) {
    final mapsEnabled = FirebaseRemoteConfigService
        .instance
        .current
        .featureGoogleMapsPickerEnabled;
    if (!mapsEnabled) {
      return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: Colors.transparent,
        builder: (_) => CustomerAddressEditorSheet(
          initialAddress: initialAddress,
          onSave: onSave,
        ),
      );
    }
    // فتح شاشة الخريطة المتكاملة الجديدة بشاشتها الكاملة وحقل البحث والكرت السفلي
    return CustomerAddressEditorScreen.open(
      context,
      initialAddress: initialAddress,
      onSave: onSave,
    );
  }

  @override
  ConsumerState<CustomerAddressEditorSheet> createState() =>
      _CustomerAddressEditorSheetState();
}

class _CustomerAddressEditorSheetState
    extends ConsumerState<CustomerAddressEditorSheet> {
  final TextEditingController _addressCtrl = TextEditingController();
  final TextEditingController _contactNameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();

  GeoLookupItem? _selectedGovernorate;
  GeoLookupItem? _selectedDistrict;

  double? _latitude;
  double? _longitude;
  String _selectedLabel = 'المنزل';
  bool _isDefault = false;
  bool _isSubmitting = false;

  final List<String> _labelPresets = const [
    'المنزل',
    'العمل',
    'استراحة',
    'أخرى',
  ];

  @override
  void initState() {
    super.initState();
    final init = widget.initialAddress;
    if (init != null) {
      _addressCtrl.text = init.address;
      _contactNameCtrl.text = init.contactName ?? '';
      _phoneCtrl.text = init.phone ?? '';
      _latitude = init.latitude;
      _longitude = init.longitude;
      _isDefault = init.isDefault;
      if (init.label != null && init.label!.isNotEmpty) {
        _selectedLabel = init.label!;
      }
    }
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _contactNameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _openMapPicker() async {
    final result = await LocationPickerScreen.open(
      context,
      initialLat: _latitude,
      initialLng: _longitude,
      initialCity: _selectedGovernorate?.name,
    );

    if (result != null) {
      setState(() {
        _latitude = result.latitude;
        _longitude = result.longitude;
      });
      AppToast.success(
        'تم التقاط إحداثيات الموقع بنجاح',
        title: 'تحديد الموقع على الخريطة',
      );
    }
  }

  Future<void> _submit() async {
    final addressText = _addressCtrl.text.trim();
    if (addressText.isEmpty) {
      AppToast.warning(
        'يرجى إدخال وصف العنوان (الشارع والمعلم البارز)',
        title: 'بيانات ناقصة',
      );
      return;
    }

    final mapsEnabled = FirebaseRemoteConfigService
        .instance
        .current
        .featureGoogleMapsPickerEnabled;
    // إلزامية الإحداثيات الصارمة عندما تكون الخريطة مفعلة؛ مع سماح الطوارئ النصي عند تعطيل الخرائط عن بُعد
    if (mapsEnabled && (_latitude == null || _longitude == null)) {
      AppToast.warning(
        'تحديد موقع التوصيل على الخريطة إلزامي لضمان دقة الشحن وتفادي أخطاء التسعير.',
        title: 'الموقع الجغرافي مطلوب',
      );
      return;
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
      districtId: _selectedDistrict?.id ?? widget.initialAddress?.districtId,
      latitude: _latitude,
      longitude: _longitude,
      contactName: _contactNameCtrl.text.trim().isNotEmpty
          ? _contactNameCtrl.text.trim()
          : null,
      phone: _phoneCtrl.text.trim().isNotEmpty ? _phoneCtrl.text.trim() : null,
      label: _selectedLabel,
      isDefault: _isDefault,
    );

    try {
      final success = await widget.onSave(createdAddress);
      // لا نغلق الـ BottomSheet إلا بعد نجاح استجابة السيرفر 100%
      if (success && mounted) {
        Navigator.of(context).pop();
      }
    } catch (_) {
      // عند حدوث أي خطأ، تبقى النافذة مفتوحة وتحتفظ ببيانات العميل بالكامل
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final isEditing = widget.initialAddress != null;

    final yemenLookupAsync = ref.watch(yemenGovernoratesProvider);
    final List<GeoLookupItem> governorates = yemenLookupAsync.when(
      data: (lookup) => lookup?.governorates ?? const [],
      loading: () => const [],
      error: (_, _) => const [],
    );

    // إذا كانت هناك محافظة سابقة مختارة، نطابق الكائن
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

    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: context.border)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // مقبض السحب (Drag Handle)
                Center(
                  child: Container(
                    width: 44,
                    height: 5,
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: context.border.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),

                // ترويسة النافذة
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: context.muted,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        Icons.add_location_alt_rounded,
                        color: context.primary,
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEditing
                                ? 'تعديل عنوان التوصيل'
                                : 'إضافة عنوان توصيل جديد',
                            style: AppTextTheme.cairo(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: context.foreground,
                            ),
                          ),
                          Text(
                            'حدد موقعك بدقة على الخريطة وسجل بيانات الاستلام',
                            style: AppTextTheme.cairo(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: context.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // 1. بطاقة الخريطة وتحديد الموقع الجغرافي (Map Card)
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: _isSubmitting ? null : _openMapPicker,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: _latitude != null
                            ? const Color(0xFF10B981).withValues(alpha: 0.08)
                            : Colors.red.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: _latitude != null
                              ? const Color(0xFF10B981).withValues(alpha: 0.6)
                              : Colors.red.withValues(alpha: 0.4),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _latitude != null
                                  ? const Color(0xFF10B981)
                                  : Colors.redAccent,
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _latitude != null
                                  ? Icons.check_circle_rounded
                                  : Icons.add_location_alt_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      _latitude != null
                                          ? 'تم تحديد الموقع على الخريطة بنجاح'
                                          : 'تحديد الموقع عبر الخريطة',
                                      style: AppTextTheme.cairo(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: _latitude != null
                                            ? const Color(0xFF059669)
                                            : Colors.redAccent,
                                      ),
                                    ),
                                    if (_latitude == null) ...[
                                      const SizedBox(width: 6),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 1.5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.red.withValues(
                                            alpha: 0.15,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          'إلزامي *',
                                          style: AppTextTheme.cairo(
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            color: Colors.red,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _latitude != null
                                      ? 'تم تحديد موقع التوصيل على الخريطة (اضغط للتعديل)'
                                      : 'انقر لفتح الخريطة وتحديد موقعك بدقة بالدبوس أو GPS',
                                  style: AppTextTheme.cairo(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: context.foreground.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            size: 16,
                            color: _latitude != null
                                ? const Color(0xFF10B981)
                                : Colors.redAccent,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // 2. اختيار تسمية العنوان (Label Chips)
                Text(
                  'نوع العنوان',
                  style: AppTextTheme.cairo(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: context.foreground,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  children: _labelPresets.map((label) {
                    final isSelected = _selectedLabel == label;
                    return ChoiceChip(
                      label: Text(label),
                      selected: isSelected,
                      selectedColor: context.primary,
                      backgroundColor: context.muted,
                      labelStyle: AppTextTheme.cairo(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? context.primaryForeground
                            : context.foreground,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: BorderSide(
                          color: isSelected ? context.primary : context.border,
                        ),
                      ),
                      onSelected: (val) {
                        if (val) setState(() => _selectedLabel = label);
                      },
                    );
                  }).toList(),
                ),

                const SizedBox(height: 14),

                // 3. اختيار المحافظة والمديرية (Geo Module)
                Row(
                  children: [
                    // المحافظة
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
                            _selectedDistrict =
                                null; // إعادة تعيين المديرية عند تغيير المحافظة
                          });
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    // المديرية
                    Expanded(
                      child: AppSelectField<GeoLookupItem>(
                        label: 'المديرية',
                        hint: districts.isEmpty
                            ? 'اختر المحافظة أولاً'
                            : 'اختر المديرية',
                        value: _selectedDistrict,
                        items: districts,
                        prefixIcon: Icons.holiday_village_rounded,
                        itemLabel: (item) => item.name,
                        onChanged: (val) {
                          setState(() => _selectedDistrict = val);
                        },
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // 4. تفاصيل الشارع والمعلم البارز (Address Description)
                AppInputField(
                  controller: _addressCtrl,
                  label: 'تفاصيل العنوان / الشارع',
                  hint: 'مثال: شارع الستين، عمارة النور، جوار بنك اليمن الدولي',
                  prefixIcon: Icons.edit_road_rounded,
                  maxLines: 2,
                ),

                const SizedBox(height: 14),

                // 5. بيانات المستلم (الاسم ورقم الهاتف)
                Row(
                  children: [
                    Expanded(
                      child: AppInputField(
                        controller: _contactNameCtrl,
                        label: 'اسم المستلم (اختياري)',
                        hint: 'الاسم الكامل',
                        prefixIcon: Icons.person_outline_rounded,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AppInputField(
                        controller: _phoneCtrl,
                        label: 'رقم هاتف المستلم',
                        hint: '77XXXXXXX',
                        prefixIcon: Icons.phone_android_rounded,
                        keyboardType: TextInputType.phone,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // 6. خيار العنوان الافتراضي (Default Address Switch)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: context.muted.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: context.border),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.star_rounded,
                        color: context.warning,
                        size: 24,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'تعيين كعنوان افتراضي',
                              style: AppTextTheme.cairo(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: context.foreground,
                              ),
                            ),
                            Text(
                              'سيتم اعتماد هذا العنوان تلقائياً لطلباتك القادمة',
                              style: AppTextTheme.cairo(
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                                color: context.mutedForeground,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch.adaptive(
                        value: _isDefault,
                        activeTrackColor: context.primary,
                        onChanged: (val) {
                          setState(() => _isDefault = val);
                        },
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // 7. زر حفظ العنوان
                AppButton(
                  text: _isSubmitting
                      ? 'جاري حفظ العنوان...'
                      : (isEditing
                            ? 'حفظ التعديلات'
                            : 'إضافة العنوان واعتماده'),
                  icon: _isSubmitting ? null : Icons.check_circle_rounded,
                  onPressed: _isSubmitting ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
