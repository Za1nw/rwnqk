# Phase 7 — Behavioral Personalization Report (v2.0)

- **الحالة:** Done locally — Awaiting Approval (جميع Feature Flags = `false`، لا تفعيل إنتاج، لم تبدأ Phase 8)
- **تاريخ التنفيذ:** 29 ديسمبر 2026
- **الفرع (`rwnaqk-backend`):** `feature/product-discovery`

---

## 1. إغلاق نقاط التحقق من Phase 6
- **توافق `BIGINT` في `SnapshotCodec.php`:**
  - إضافة ترميز `pack64_gz` (`pack('J*', ...)` / `unpack('J*', ...)`) مع `selectOptimalFormat()` الذي يختار `pack_gz` (`uint32`) تلقائياً للمعرفات الاعتيادية ويتحول إلى `pack64_gz` (`uint64`) إذا تجاوز أي معرّف `4,294,967,295`، مع رفض القيم السالبة (`InvalidArgumentException`) ورمي `OverflowException` عند محاولة ضغط ID أكبر من `uint32` في `pack_gz`.
  - اختبار `test_snapshot_codec_bigint_pack64_round_trip` ✅.
- **حالة الاختبارات المتكاملة:** `DiscoverySessionsAndCursorTest` (5/5 ✅) + `BehavioralPersonalizationTest` (4/4 ✅).

---

## 2. مكونات Phase 7 المنفّذة (`rwnaqk-backend`)
### أ) قاعدة البيانات (`2026_12_29_000005_create_customer_interest_profiles_table.php`)
- جدول `customer_interest_profiles`:
  - `PRIMARY KEY (customer_id, interest_type, interest_id)` (صف واحد فقط لكل عميل + نوع + معرّف).
  - الأعمدة: `interest_score DECIMAL(8,4)`, `confidence DECIMAL(5,4)`, `signal_count INT`, `signal_types_mask TINYINT`, `last_interaction_at TIMESTAMP`, `updated_at TIMESTAMP`.
  - فهارس: `idx_cip_prune (customer_id, interest_type, interest_score)` و`idx_cip_decay_cleanup (last_interaction_at)`.

### ب) الإعدادات (`config/discovery.php` → `personalization`)
- حدود لكل عميل: **20 تصنيفاً** و**10 علامات تجارية** (`30` صفاً كحد أقصى).
- `decay_half_life_days: 30.0`، `inactive_ttl_days: 90`.
- الأوزان: `viewed: +1`, `engaged_view: +2`, `favorited: +5`, `added_to_cart: +7 (×0.5 = 3.5)`, `purchased: +12`, `unfavorited: -3`.
- شرائح `(g, a, p)`:
  - `anonymous / opt-out`: `(1.00, 0.00, 0.00)`
  - `known_gender_no_history`: `(0.95, 0.05, 0.00)`
  - `limited`: `(0.80, 0.05, 0.15)`
  - `medium`: `(0.65, 0.05, 0.30)`
  - `rich`: `(0.45, 0.05, 0.50)`

### ج) الخدمات (`Modules/Shop/app/Services/Discovery/`)
1. **`CustomerInterestService.php`:**
   - **لا ينشئ ملفات للزوار المجهولين** ولا للحسابات المحذوفة ولا للعملاء المفعّلين لـ `personalization_opt_out`.
   - يتجاهل `product_impression` تماماً.
   - يستخدم **التصنيف الأساسي الواحد فقط** + العلامة التجارية (لا مضاعفة أب/فرع).
   - تطبيق **Time Decay كسول (Lazy)** بنصف عمر 30 يوماً عند التحديث وعند القراءة (صفر full-table scan دوري).
   - Pruning ذري داخل Transaction يحفظ أقوى 20 تصنيفاً و10 علامات تجارية ويحذف الأضعف.
   - `deleteProfileForCustomer()` لمسح بيانات العميل عند حذف الحساب أو تعطيل التخصيص.
2. **`BehavioralPersonalizationService.php`:**
   - دمج هجين `Global + Audience + Personal` عبر إعادة استخدام `ProductAudienceResolver` و`AudienceAwareRankingService` (صفر N+1).
   - عند غياب الجنس يُعاد وزن `Audience` إلى `Global`؛ عند انخفاض الثقة يُخفَّض `p` ويُعاد الفرق إلى `Global`.
   - لا يخفي أي منتج ولا يخزن درجات منتجات لكل عميل في DB.

---

## 3. تقدير التخزين لـ `customer_interest_profiles` (حد أقصى 30 صفاً/عميل، ~90–120 بايت/صف شامل الفهرس في InnoDB)
| عدد العملاء النشطين (المحتفظ بهم) | أقصى عدد صفوف | الحجم التقديري (بيانات + فهارس) |
|---:|---:|---:|
| **1,000 عميل** | `≤ 30,000` صف | **~2.7 – 3.6 MB** |
| **10,000 عميل** | `≤ 300,000` صف | **~27 – 36 MB** |
| **100,000 عميل** | `≤ 3,000,000` صف | **~270 – 360 MB** |

*(في الواقع الفعلي أقل بكثير لأن معظم العملاء لديهم أقل من 30 بُعداً نشطاً، ومع تنظيف `pruneInactiveProfiles()` للغير نشطين بعد 90 يوماً).*

---

## 4. نتائج الاختبارات الفعلية
- `BehavioralPersonalizationTest`: **`OK (4 tests, 19 assertions)` في `6.594s` ✅**
- `DiscoverySessionsAndCursorTest`: **`5/5 passed` ✅**

**ما لم يُنفّذ (التزاماً بحدود المرحلة):**
- لم تبدأ **Phase 8 — Integration (Laravel API / Flutter / Admin)**.
- جميع Feature Flags ما تزال `false`.
- لم تُنفّذ أي Migrations على الإنتاج.

---

## 5. خطة التراجع (Rollback)
```bash
php artisan migrate:rollback --path=Modules/Shop/database/migrations/2026_12_29_000005_create_customer_interest_profiles_table.php
```

**بانتظار مراجعتك واعتمادك قبل الانتقال إلى Phase 8 — Laravel API, Flutter & Admin Integration.**
