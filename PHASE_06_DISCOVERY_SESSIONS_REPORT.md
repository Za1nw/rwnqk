# Phase 6 — Stable Discovery Sessions & Opt-in Cursor Pagination Report (v2.0)

- **الحالة:** Done locally — Awaiting Approval (جميع Feature Flags = `false`، لا تكامل Flutter شامل بعد، لم تبدأ Phase 7)
- **تاريخ التنفيذ:** 29 ديسمبر 2026
- **الفرع (`rwnaqk-backend`):** `feature/product-discovery`

---

## 1. Two-Stage Ranking وتحسين `DiversityRankingService`
- تم تطوير `DiversityRankingService` لاستخدام **Two-Stage Ranking**:
  - تطبيق MMR Re-ranking على مقدمة محدودة (`head_size = 200` افتراضياً، قابل للضبط) مع **حساب مسبق** للخصائص (`_primary_cat`, `_brand_id`, `_price_tier`, `_parent_id`, `_cat_set` hash map بدل `array_intersect`).
  - إلحاق بقية المنتجات بترتيب `ExplorationService` الثابت دون حذف أو تكرار (**وصول 100% للكتالوج**).
- **تحصين إضافي في Phase 4 (`ProductRankingService`):** استخدام هامش أمان زمني صارم (`updated_at < $snapshotAt->subSecond()`) لمنع فقدان تحديثات `dirty_for_ranking` التي تحدث في الثانية نفسها على أعمدة `TIMESTAMP` في MySQL.

### مقارنة `head_size` على كتالوج 5,000 منتج
| الإعداد | الزمن الفعلي (مع Exploration) | المخرجات | تصنيفات Top 24 | علامات Top 24 |
|---|---:|---:|---:|---:|
| Full MMR (السابق في Phase 5) | `9,654.93 ms` | `5,000` | `10` | `8` |
| **`head_size = 100`** | `129.22 ms` | `5,000` | `10` | `8` |
| **`head_size = 200` (الافتراضي ✅)** | **`157.17 ms` (أسرع بـ 61×)** | `5,000` | `10` | `8` |
| **`head_size = 300`** | `219.73 ms` | `5,000` | `10` | `8` |

---

## 2. مقارنة تخزين Snapshots (`pack_gz` مقابل `json`) وتقدير السعة

| عدد المنتجات | `json` | `pack_gz` | نسبة التوفير | فك ضغط `pack_gz` | 100 جلسة نشطة | 1,000 جلسة نشطة | 10,000 جلسة نشطة |
|---|---:|---:|---:|---:|---:|---:|---:|
| **1,000** | `3,894 B` | **`1,738 B`** | `55.4%` | `0.141 ms` | `0.17 MB` | `1.66 MB` | `16.57 MB` |
| **5,000** | `23,894 B` | **`9,752 B`** | `59.2%` | `0.350 ms` | `0.93 MB` | `9.30 MB` | `93.00 MB` |
| **10,000** | `48,895 B` | **`20,609 B`** | `57.9%` | `1.059 ms` | `1.97 MB` | `19.65 MB` | `196.54 MB` |

---

## 3. الملفات الجديدة والمعدّلة (`rwnaqk-backend`)
- `Modules/Shop/database/migrations/2026_12_29_000004_create_product_discovery_sessions_table.php` (`UNIQUE(principal_scope, filters_hash, sort_context, ranking_version)`, `idx_pds_expires_at`, `idx_pds_scope_created`).
- `Modules/Shop/app/Services/Discovery/SnapshotCodec.php` (`pack_gz` big-endian `uint32` + gzip، و`json`).
- `Modules/Shop/app/Services/Discovery/DiscoveryCursorCodec.php` (HMAC-SHA256 Base64URL cursor مربوط بالجلسة والمالك والفلاتر ووقت الانتهاء).
- `Modules/Shop/app/Services/Discovery/DiscoverySessionService.php`:
  - إعادة استخدام الجلسة الصالحة ومنع الإنشاء المتزامن المكرر (`UniqueConstraintViolationException`).
  - حد أقصى `5` جلسات نشطة لكل مالك، وتنظيف محدود الحجم `pruneExpiredSessions()`.
  - `readPage()` يتحقق من الأهلية الحالية ويتخطى غير المؤهل دون إعادة ترتيب ودون إعادة إظهار ما تم تجاوزه.
  - `invalidateSessionsForPrincipal()` عند تسجيل الخروج أو تغيير تفضيلات الخصوصية.
- `Modules/Shop/tests/Feature/DiscoverySessionsAndCursorTest.php`.
- تعديلات: `config/discovery.php` (قسم `sessions` + `head_size=200`)، `DiversityRankingService.php`، `ProductRankingService.php`.

---

## 4. نتائج الاختبارات الفعلية
- `php vendor/bin/phpunit Modules/Shop/tests/Feature/DiscoverySessionsAndCursorTest.php Modules/Shop/tests/Unit/DiversityAndExplorationTest.php`:
  **`OK (12 tests, 51 assertions)` في `7.310s`, Memory `76 MB` ✅**

**ما تم تغطيته:** إعادة استخدام الجلسة، تصفح متعدد الصفحات بلا تكرار/نقص، تخطي المنتجات النافدة دون إعادة إظهارها، رفض العبث بـ cursor ورفض استخدامه عبر حساب أو فلاتر مختلفة، انتهاء الصلاحية (`30m`/`60m`)، الحد الأقصى للجلسات لكل مالك، الإلغاء عند logout/opt-out، والتنظيف الآمن.

---

## 5. ما لم يُنفّذ والتراجع (Rollback)
- لم تبدأ **Phase 7 — Behavioral Personalization**.
- لم يتغير API العام الافتراضي أو تطبيق Flutter.
- التحقق التشغيلي على حاوية MySQL مخصصة بإصدار مطابق للإنتاج يبقى بوابة ما قبل الإطلاق (Phase 9).
- **التراجع (Rollback):**
  ```bash
  php artisan migrate:rollback --path=Modules/Shop/database/migrations/2026_12_29_000004_create_product_discovery_sessions_table.php
  ```

---

**بانتظار مراجعتك واعتمادك قبل الانتقال إلى Phase 7 — Behavioral Personalization.**
