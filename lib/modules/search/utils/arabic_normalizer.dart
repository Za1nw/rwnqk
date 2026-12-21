/// موحّد النصوص العربية والإنجليزية المتوافق مع `ArabicNormalizer` في Laravel.
///
/// يطبّق نفس قواعد التطبيع المحافظة لتوحيد مقارنة سجل البحث المحلي ومفاتيح كاش LRU:
/// - أ / إ / آ => ا
/// - ة => ه
/// - ى => ي
/// - إزالة التشكيل والحركات والتطويل (ـ)
/// - دمج المسافات المتكررة وإزالة الفراغات الطرفية
/// - تحويل الأحرف اللاتينية إلى صغيرة
abstract final class ArabicNormalizer {
  static final RegExp _diacriticsAndTatweel = RegExp(
    r'[\u0640\u064B-\u065F\u0670\u06D6-\u06ED]',
  );

  static final RegExp _whitespaceRuns = RegExp(r'\s+');

  static String normalize(String? value) {
    if (value == null || value.isEmpty) return '';

    var text = value.replaceAll(_diacriticsAndTatweel, '');
    text = text
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي');
    text = text.toLowerCase();
    text = text.replaceAll(_whitespaceRuns, ' ');
    return text.trim();
  }
}
