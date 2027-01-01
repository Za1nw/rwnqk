# Phase 4 — Global Ranking & Audience-Aware Ranking Report (v2.0)

- **الحالة:** Done locally — Awaiting Approval (جميع Feature Flags = `false`، لا تغيير على ترتيب المنتجات الحي، لا Diversity أو Personalization سلوكي بعد)
- **تاريخ التنفيذ:** 29 ديسمبر 2026
- **الفرع (`rwnaqk-backend`):** `feature/product-discovery`

---

## 1. نطاق ما تم تنفيذه

### أ) قاعدة البيانات والمهاجرة الإضافية
- `Modules/Shop/database/migrations/2026_12_29_000003_create_product_ranking_tables.php`:
  - عمود `published_at` nullable مفهرس (`idx_products_published_at`) على `products`.
  - جدول `product_ranking_scores` (سجل واحد لكل منتج): `product_id` PK، `popularity_score`, `freshness_score`, `engagement_score`, `quality_score`, `base_score`, `ranking_version`, `score_revision`, `calculated_at` مع فهرس `idx_prs_base_score` و`idx_prs_version_calc`.
- **حفظ تاريخ النشر الأول:** `UpsertProductAction` يضبط `published_at = now()` **مرة واحدة فقط** عند أول انتقال إلى `status = true` ولا يعدله عند التعديلات العادية. وللمنتجات القديمة يستخدم `created_at` كخيار احتياطي.

### ب) الإعدادات الإصدارية (`config/discovery.php` → `ranking`)
- `version`: `'v1.0'`
- الأوزان: `popularity: 0.35`, `freshness: 0.25`, `engagement: 0.25`, `quality: 0.15`.
- دمج الجمهور: `global: 0.95`, `audience: 0.05`.
- نصف العمر: `freshness_half_life_days: 14.0`, `popularity_half_life_days: 30.0`.
- التنعيم وCold Start: `smoothing_alpha: 2.0`, `smoothing_beta: 20.0`, `cold_start_engagement_prior: 50.0`, `cart_low_trust_weight: 0.5`, `popularity_log_cap: 50.0`.

### ج) الخدمات المستقلة (`Modules/Shop/app/Services/Discovery/`)
1. **`GlobalRankingCalculator.php`** (Pure PHP، صفر استعلامات DB، جميع الدرجات ضمن `[0.00, 100.00]` ومحددة `finite`):
   - **Popularity (35%):** صافي المبيعات المؤكدة (`max(0, purchased_qty - reversed_qty)`) مع exponential time decay (30d) وتطبيع لوغاريتمي `log1p`.
   - **Freshness (25%):** `100 × 2^(-age_days / 14)` بالاعتماد على `published_at ?? created_at`.
   - **Engagement (25%):** نسب `view/impression`, `engaged/view`, `favorite/view`, `cart/view` (السلة مخفّضة الثقة `0.5`) مع Bayesian smoothing، بلا قسمة على صفر، وبلا مضاعفة احتساب المبيعات؛ عند انعدام البيانات يُعاد prior محايد `50.0`.
   - **Quality (15%):** اكتمال البيانات الفعلية فقط (صور، وصف، سعر موجب، تصنيف، علامة، خصائص/متغيرات) — بدون تقييمات وهمية.
2. **`ProductRankingService.php`**:
   - `recalculateDirty()` يعيد حساب المنتجات المتأثرة فقط (`dirty_for_ranking = true`) ويصفّر العلم.
   - `recalculateAllChunked()` لإعادة الحساب الشامل على دفعات محدودة (`200` منتج/دفعة).
   - حارس منع الكتابة القديمة (`calculated_at < existing.calculated_at` → مرفوض مع `skipped_stale`).
3. **`AudienceAwareRankingService.php`**:
   - يعيد استخدام `ProductAudienceResolver` (Phase 1) مع تحميل التصنيفات مرة واحدة (**صفر N+1**).
   - تطبيع جنس العميل الموجود فعلياً (`male`/`female` فقط — بلا استنتاج).
   - الدرجات: مطابق أو `unisex` = `100.0`، `unknown` = `50.0`، جنس آخر = `0.0`.
   - الدمج: `95% × base_score + 5% × audience_score`؛ وعند عدم معرفة الجنس أو تعطيل التخصيص → `100% × base_score`.
   - **لا يخفي/يستبعد أي منتج** ولا يخزن درجات منفصلة لكل جنس أو عميل في DB.

---

## 2. نتائج الاختبارات والـ Benchmark الفعلية
| الاختبار / الأمر | النتيجة | التفاصيل |
|---|---|---|
| `GlobalRankingCalculatorTest` | **PASS ✅** | **4 tests, 18 assertions** (`0.061s`, Pure Unit) |
| `ProductRankingAndAudienceAwareTest` + `DiscoveryBackgroundProcessingTest` | **PASS ✅** | **9 tests, 44 assertions** (بما فيها حارس التزامن، `published_at`، دمج 95/5 بلا إخفاء، والتحصين الذري لـ Phase 3) |

### أداء `GlobalRankingCalculator` (Pure Scoring Benchmark)
| حجم الكتالوج | الزمن الفعلي | متوسط الدرجة | ذروة الذاكرة |
|---|---:|---:|---:|
| **1,000 منتج** | **`259.52 ms`** | `41.96` | `16 MB` |
| **5,000 منتج** | **`887.35 ms`** | `41.88` | `16 MB` |
| **10,000 منتج** | **`1,483.12 ms`** | `41.87` | `16 MB` |

---

## 3. ما لم يُنفّذ (التزاماً بحدود المرحلة)
- لم يُبدأ Diversity Ranking (Phase 5) أو Sessions/Pagination (Phase 6) أو Personalization السلوكي (Phase 7).
- لم يتغير ترتيب المنتجات الحالي في API العام أو Flutter.
- لم تُنفّذ أي Migrations على الإنتاج ولم تُفعّل أي Feature Flags.
- **تحقق تشغيلي متبقٍ:** اختبار InnoDB الفعلي على حاوية MySQL (يتوفر Docker `29.7.2` محلياً) قبل تفعيل الإنتاج.

---

## 4. خطة التراجع (Rollback)
1. إبقاء جميع الـ Feature Flags على `false`.
2. التراجع المحلي عند الحاجة:
   ```bash
   php artisan migrate:rollback --path=Modules/Shop/database/migrations/2026_12_29_000003_create_product_ranking_tables.php
   ```
3. لا تتأثر أي واجهات عرض قائمة أو بيانات مبيعات.

---

**بانتظار مراجعتك واعتمادك قبل الانتقال إلى Phase 5 — Diversity & Controlled Exploration.**
