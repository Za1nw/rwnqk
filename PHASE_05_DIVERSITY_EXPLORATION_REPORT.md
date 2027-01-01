# Phase 5 — Diversity & Controlled Exploration Report (v2.0)

- **الحالة:** Done locally — Awaiting Approval (جميع Feature Flags = `false`، لا Sessions/Cursor Pagination بعد، لم تبدأ Phase 6)
- **تاريخ التنفيذ:** 29 ديسمبر 2026
- **الفرع (`rwnaqk-backend`):** `feature/product-discovery`

---

## 1. إغلاق نقاط Phase 4 قبل البدء
1. **إصلاح سباق `dirty_for_ranking` في `ProductRankingService::recalculateDirty()`:**
   - تم التقاط `$snapshotAt = CarbonImmutable::now('UTC')` **قبل** قراءة المؤشرات، وتقييد التصفير بـ `where('updated_at', '<=', $snapshotAt)` حتى لا يُمسح أي تحديث تفاعلات متزامن وصل أثناء حساب الدرجات.
2. **جدولة إعادة الحساب الدوري للحداثة وTime Decay:**
   - إضافة أوامر وجدولة في `routes/console.php` (خلف `PRODUCT_DISCOVERY_ENABLED` مع `withoutOverlapping()`):
     - `discovery:recalculate-dirty-rankings` (كل 15 دقيقة).
     - `discovery:recalculate-all-rankings` (يومياً لضمان دقة `Freshness` و`Time Decay` حتى بلا تفاعلات جديدة).
     - أمر CLI: `discovery:recalculate-rankings --full --chunk=200`.
3. **حالة Docker MySQL:** تم التحقق من وجود الصورة `mysql:latest` مخبأة محلياً في `Docker Engine 29.7.2` (تُخصَّص للتشغيل المعزول في بوابة التحقق قبل الإنتاج).

---

## 2. مكونات Phase 5 المنفّذة (`Modules/Shop/app/Services/Discovery/`)
- **`config/discovery.php`** (قسما `exploration` و`diversity`):
  - حصص الاستكشاف: `high_perf: 50%`, `new: 20%`, `low_exposure: 20%`, `explore: 10%`.
  - حدود: `new_max_age_days: 14`, `low_exposure_max_impressions: 20`, `perturbation_max: 0.06`.
  - قواعد التنويع: `mmr_lambda: 0.80`, `window_size: 12`, `lookahead_size: 48`, `max_category_per_window: 3`, `max_brand_streak: 2`.
- **`ExplorationService.php`** (Pure PHP، صفر DB):
  - تصنيف حصري لكل منتج مرة واحدة (`new` → `low_exposure` → `high_perf` → `explore`) وإعادة توزيع الحصص عند نقص أي فئة.
  - Seeded perturbation محكوم بـ `hash('sha256', "$seed|$productId")`.
  - ضمان عدم التكرار وإمكانية الوصول إلى **100%** من المنتجات المؤهلة.
- **`DiversityRankingService.php`** (Pure PHP، نافذة منزلقة `O(N × W)`):
  - MMR-inspired re-ranking يستقبل درجة `relevance_score` من `AudienceAwareRankingService` ويحافظ على `_perturbed_score` من `ExplorationService`.
  - تشابه يجمع التصنيف الرئيسي/الفرعي + العلامة التجارية (لا يعاقب `null` كعلامة واحدة!) + الشريحة السعرية + `parent_id`.
  - تخفيف مرن للقيود داخل سياق `category` / `brand` أو عند ندرة البدائل (لا يحذف أي منتج أبداً).
  - تجاوز كامل للخوارزمية (`bypass`) في سياقات `search` والترتيب الصريح (`price_asc`, `price_desc`, `newest`, `popular`, `rating`).

---

## 3. المقارنة الكمية قبل التنويع وبعده (كتالوج 1,000 منتج مائل لتصنيف وعلامة واحدة)

| النافذة | التصنيفات المختلفة | العلامات المختلفة | أقصى تتابع للعلامة | متوسط الملاءمة (`Avg Relevance`) |
|---|---:|---:|---:|---:|
| **Top 12 — قبل** | `1` | `1` | `12` | `97.55` |
| **Top 12 — بعد** | **`9`** | **`8`** | **`1`** | `95.57` (`-1.98`) |
| **Top 24 — قبل** | `1` | `1` | `24` | `97.13` |
| **Top 24 — بعد** | **`10`** | **`8`** | **`1`** | `95.25` (`-1.88`) |
| **Top 48 — قبل** | `10` | `8` | `25` | `96.29` |
| **Top 48 — بعد** | **`10`** | **`8`** | **`2`** | `94.24` (`-2.05`) |

---

## 4. نتائج الاختبارات وأداء 1k / 5k / 10k منتج

### الاختبارات
- `DiversityAndExplorationTest` + `GlobalRankingCalculatorTest` + `ProductAudienceResolverTest`:
  **`OK (22 tests, 71 assertions)` في `0.302s`, Memory `36 MB` ✅**

### Benchmark التنويع + الاستكشاف (على كامل القائمة)
| حجم الكتالوج | المخرجات (صفر تكرار) | الزمن الفعلي | ذروة الذاكرة |
|---|---:|---:|---:|
| **1,000 منتج** | `1,000` | `1,955.54 ms` | `16 MB` |
| **5,000 منتج** | `5,000` | `9,654.93 ms` | `24 MB` |
| **10,000 منتج** | `10,000` | `18,552.03 ms` | `42 MB` |

> [!TIP]
> **توصية أداء مباشرة للمرحلة السادسة (Phase 6):**  
> تطبيق MMR الكامل على 10,000 منتج في PHP يستغرق ~`18.5s` لأنه يفحص نافذة `lookahead=48 × window=12` لكل موضع. عند إنشاء `Session Snapshot` في Phase 6، يجب تطبيق `DiversityRankingService` على **مقدمة الكتالوج فقط (أول 200–300 منتج، بزمن ~`400–600 ms`)** وإلحاق بقية المنتجات بترتيب `ExplorationService` الثابت؛ بذلك نحصل على تنويع فائق في الصفحات الأولى مع سرعة عالية جداً وتغطية 100% للكتالوج.

---

## 5. ما لم يُنفّذ وخطة التراجع
- لم تبدأ **Phase 6** (تخزين جلسات الاكتشاف أو Cursor Pagination).
- جميع Feature Flags ما تزال `false`، ولا توجد Migrations جديدة في هذه المرحلة.
- **التراجع (Rollback):** التراجع عن ملفي `ExplorationService.php` و`DiversityRankingService.php` وتعديلات `config/discovery.php` و`routes/console.php`؛ لا أثر على قاعدة البيانات أو واجهة المستخدم الحالية.

---

**بانتظار مراجعتك واعتمادك قبل الانتقال إلى Phase 6 — Stable Discovery Sessions & Pagination.**
