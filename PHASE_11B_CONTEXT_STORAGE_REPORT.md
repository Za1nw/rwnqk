# RWNAQK Product Discovery V3.0 — Phase 11B: Contextual Interest Storage & Collection Report

**التاريخ:** 30 ديسمبر 2026  
**الحالة:** مكتمل محلياً ومُختبر على PHPUnit وMySQL/InnoDB الفعلي — بانتظار الاعتماد قبل بدء Phase 11C  
**الفرع:** `feature/product-discovery`  
**المرجع المعماري:** `RWNAQK_Product_Discovery_V3_Implementation_Plan.md` + [PHASE_11A_CONTEXT_AUDIT.md](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/PHASE_11A_CONTEXT_AUDIT.md)

---

## 1. الملخص التنفيذي

تم تنفيذ **Phase 11B — Contextual Interest Storage & Collection** كامتداد آمن ومحكوم خلف Feature Flags معطّلة افتراضياً (`false`) فوق محرك Product Discovery V2.0، لإغلاق الثغرات الجذرية الخمس التي أثبتها تدقيق Phase 11A دون المساس بخوارزميات الترتيب الحالية أو عقود API أو بيئة الإنتاج:

1. **التخزين السياقي المركب (Contextual Multi-Interest + Recent Intent):** إنشاء جدولي `customer_context_interests` (بحد أقصى **30 سياقاً** لكل عميل، نصف عمر **30 يوماً**، وتنظيف خمول بعد **90 يوماً**) و`customer_recent_intents` (بحد أقصى **10 سياقات** لكل عميل، نصف عمر **30 دقيقة**، وصلاحية **24 ساعة**) بمفتاح أساسي مركب `(customer_id, category_id, brand_key, audience)` وقيود `CHECK` على مستوى محرك InnoDB تضمن التطابق الصارم بين `brand_key` و`brand_id` وعدم تكرار صفوف العلامة غير المحددة (`brand_key = 0 <=> brand_id IS NULL`).
2. **توحيد حل التصنيف الورقي الفعلي (`ProductContextResolver`):** استبدال الاستعلامات المبتورة (`ORDER BY pcm.category_id ASC`) بخدمة موحدة تحترم `primary_category_id` الصالح، وتستبعد التصنيفات الأب عند ارتباط السلسلة الهرمية بالمنتج، وتمتنع بأمان (`null` / `ambiguous_multi_branch`) عند وجود عدة فروع ورقية مستقلة وغير محسومة بدلاً من التخمين العشوائي بحسب الـ ID أو العمق. جرى ربطها بشكل متطابق عبر الاستقبال والتجميع والمشتريات والمفضلة والترتيب ومعاينة التوصيات وإحصائيات التصنيفات الإدارية.
3. **إصلاحات الدقة المفقودة في V2:**
   - إصلاح فقدان المتغير `$customerId` داخل `use (...)` في `DiscoveryBusinessEventRecorder::syncFulfillmentItemQuantities()` بحيث تُسجَّل إشارة `product_purchased (+12)` فعلياً في V2 وV3 مع ضمان عدم المضاعفة (`delta_purchased = 0`) عند إعادة المحاولة أو تشغيل `discovery:reconcile-purchases`.
   - إصلاح مضاعفة `total_signals` في كلٍّ من `CustomerInterestService::getDecayedProfile()` (`max($categorySignals, $brandSignals)`) و`CustomerContextInterestService::getDecayedProfiles()` (`max($longSignals, $recentSignals)`).
4. **حماية الخصوصية الذرية (`Privacy Epoch` + `privacy_reset_at`):** تطبيق قفل صف مشترك (`SELECT ... FROM customers WHERE id = ? FOR UPDATE`) داخل المعاملات الذرية عبر مسارات تحديث الاهتمامات والنشاط اليومي والانسحاب (`opt-out`) وحذف الحساب. يمنع هذا القفل مع رقم الحقبة `privacy_epoch` وطابع `privacy_reset_at` أي دفعة قديمة في الطابور أو أحداث متأخرة مخزنة محلياً على جهاز العميل (Offline Delayed Events) من إعادة بناء ملف الاهتمامات حتى لو أوقف العميل التخصيص ثم أعاد تفعيله لاحقاً، ويرفض بأمان أي دفعة تفتقر إلى `privacy_epoch` بعد حدوث أي تصفير سابق (`privacy_epoch > 1`).

---

## 2. الملفات المنشأة والمعدّلة

### ملفات جديدة
| الملف | الوصف |
|---|---|
| [2026_12_30_000002_create_customer_context_interest_tables.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/database/migrations/2026_12_30_000002_create_customer_context_interest_tables.php) | Migration إضافية محلية لإنشاء `customer_context_interests` و`customer_recent_intents` مع الفهارس المركبة وقيود `CHECK` في MySQL/MariaDB. |
| [ProductContextResolver.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductContextResolver.php) | المحلل الموحد للتصنيف الورقي الفعلي والعلامة والجمهور المستهدف (`resolveManyByProductIds`, `resolveManyFromRows`, `resolveEffectiveCategory`). |
| [CustomerContextInterestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CustomerContextInterestService.php) | خدمة تخزين وقراءة وتقليم وتنظيف السياقات الطويلة والنية الحديثة والتحقق الذري من `privacy_epoch` و`privacy_reset_at`. |
| [CustomerContextInterestStorageTest.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/tests/Feature/CustomerContextInterestStorageTest.php) | حزمة اختبارات التكامل والوحدة الشاملة لمرحلة Phase 11B (6 اختبارات شاملة، 98 تحققاً). |

### ملفات معدّلة (تغييرات محلية محدودة النطاق)
| الملف | التعديل المنفذ |
|---|---|
| [config/discovery.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/config/discovery.php) | إضافة أعلام V3 الأربعة (`context_collection_enabled`, `context_ranking_enabled`, `recent_intent_enabled`, `context_admin_enabled` — جميعها `false` افتراضياً) وإعدادات `context_interests` (`30` / `10` حدود، `30d` / `30m` أنصاف أعمار، `90d` / `24h` TTL، `7200s` أقصى عمر للنية الحديثة). |
| [ProductAudienceResolver.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductAudienceResolver.php) | إضافة معامل اختياري `$skipPreloadIfSeeded = false` لتجنب إعادة تحميل شجرة التصنيفات عند تغذيتها مسبقاً من `ProductContextResolver`. |
| [DiscoveryPrivacyService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryPrivacyService.php) | تدوير `privacy_epoch` ذرياً تحت `lockForUpdate()` وتسجيل `privacy_reset_at` وحذف صفوف V2 وV3 الطويلة والحديثة والنشاط اليومي والجلسات النشطة، مع الحفاظ على `privacy_epoch` عند إعادة التفعيل (`opt-in`). |
| [DiscoveryPrincipalResolver.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryPrincipalResolver.php) | استخراج `privacy_epoch` من جلسة العميل الموثوقة وقت استقبال الطلب دون استعلام إضافي. |
| [ProductEventsApiController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/Api/ProductEventsApiController.php) | تمرير `privacy_epoch` إلى `DiscoveryBatchIngestService`. |
| [DiscoveryBatchIngestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchIngestService.php) | حفظ `privacy_epoch` ولقطة `product_contexts` (عند تفعيل `context_collection_enabled`) داخل `payload` المؤقت للدفعة دون المساس بـ `payload_hash` الخاص بإعادة محاولات العميل. |
| [DiscoveryBatchAggregatorService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchAggregatorService.php) | التحقق من التصنيف الورقي عبر `ProductContextResolver`، وتمرير `privacy_epoch` إلى خدمات الاهتمامات والنشاط اليومي، وتنفيذ الكتابة المزدوجة المؤقتة إلى V2 وV3 خلف `context_collection_enabled` ثم تفريغ `payload` إلى `NULL`. |
| [DiscoveryBusinessEventRecorder.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBusinessEventRecorder.php) | إصلاح تمرير `$customerId` داخل معاملة `syncFulfillmentItemQuantities()`، واعتماد `ProductContextResolver`، والكتابة المزدوجة الموثوقة للمشتريات والمفضلة مع احترام `privacy_epoch` و`privacy_reset_at`. |
| [CustomerInterestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CustomerInterestService.php) | ربط كتابات V2 بقفل `lockCustomerAndVerifyPrivacy()` وطابع `privacy_reset_at`، وإصلاح `total_signals` إلى `max($categorySignals, $brandSignals)`، وإضافة `pruneInactiveProfiles()` المحدودة الدفعات. |
| [CustomerEngagementService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CustomerEngagementService.php) | التحقق الذري من `privacy_epoch` وفلترة الأحداث الأقدم من `privacy_reset_at` قبل تحديث `customer_daily_engagement`. |
| [ProductDiscoveryService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php) | توحيد تحديد `primary_category_id` الفعلي للمرشحين في الترتيب والمعاينة عبر `ProductContextResolver` (دون تغيير أي وزن أو خوارزمية ترتيب). |
| [BehavioralPersonalizationService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/BehavioralPersonalizationService.php) | استخدام `ProductContextResolver` عند حساب درجات المنتجات Eloquent بدلاً من `categories->first()`. |
| [DiscoveryAdminStatusController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/DiscoveryAdminStatusController.php) | توحيد تجميع أكثر التصنيفات تفاعلاً عبر `ProductContextResolver` بدلاً من `orderBy('pcm.category_id')`. |
| [DiscoveryMaintenanceService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryMaintenanceService.php) و [routes/console.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/routes/console.php) | ربط التنظيف المحدود (`<= 500` صف لكل دفعة) لجدولي V3 وجدول V2 الخامل ضمن `pruneExpiredData()` والمجدول اليومي `discovery:prune-expired` والأمر `php artisan discovery:prune`. |

*(كما أُزيل الملف العارض الفارغ `rwnaqk-backend/count())` الذي نتج سابقاً عن إعادة توجيه طرفية).*

---

## 3. تصميم الجداول والقيود (`Schema & CHECK Constraints`)

- **`customer_context_interests`** (الاهتمامات السياقية طويلة المدى — حد `30` صفاً/عميل):
  - المفتاح الأساسي المركب: `PRIMARY KEY (customer_id, category_id, brand_key, audience)`
  - الفهارس المساعدة:
    - `idx_cci_customer_last (customer_id, last_interaction_at)`
    - `idx_cci_inactive_cleanup (last_interaction_at)`
  - قيد العلامة التجارية على مستوى InnoDB:
    `CHECK ((brand_id IS NULL AND brand_key = 0) OR (brand_id IS NOT NULL AND brand_id > 0 AND brand_key = brand_id))`
  - قيد الجمهور على مستوى InnoDB:
    `CHECK (audience IN ('male', 'female', 'unisex', 'unknown'))`
- **`customer_recent_intents`** (النية السياقية قصيرة المدى داخل الجلسة — حد `10` صفوف/عميل، TTL `24h`):
  - المفتاح الأساسي المركب: `PRIMARY KEY (customer_id, category_id, brand_key, audience)`
  - الفهارس المساعدة:
    - `idx_cri_customer_last (customer_id, last_interaction_at)`
    - `idx_cri_expires_at (expires_at)`
  - يطبق قيود `CHECK` ذاتها لـ `brand_key` و`audience`.

---

## 4. نتائج الاختبارات الفعلية (`PHPUnit` و `MySQL/InnoDB`)

### أولاً: اختبارات PHPUnit (تغطية Phase 11B + انحدار المراحل 1–10D)
| الحزمة الاختبارية | الحالة | التفاصيل |
|---|---|---|
| `CustomerContextInterestStorageTest` *(جديد — Phase 11B)* | **PASS** | `6/6` اختبارات (`98 assertions`) — تعطيل الأعلام افتراضياً، `ProductContextResolver` (الورقة العميقة + احترام `primary_category_id` + الامتناع عند تعدد الفروع المستقلة + تجاهل المحذوف)، تطابق `brand_key=0` ومنع التكرار، إصلاح `$customerId` في الشراء وعدم المضاعفة، إصلاح `total_signals` في V2 وV3، حماية `privacy_epoch` + `missing_epoch_after_reset` + `privacy_reset_at` ضد الدفعات المتأخرة، الأحداث المتأخرة (`>2h`)، حدود `30` و`10`، عزل الحسابات، وتنظيف `discovery:prune`. |
| `BehavioralPersonalizationTest` + `BehavioralPersonalizationRuntimeTest` | **PASS** | `7/7` اختبارات — توافق كامل مع مسار V2 الحالي وتفريغ `payload`. |
| `CustomerDailyEngagementTest` + `ActiveCustomersAnalyticsTest` + `CustomerInsightsProfileTest` | **PASS** | `7/7` اختبارات — سلامة النشاط اليومي وصلاحيات الإدارة ومعاينة التوصيات. |
| `ProductDiscoveryIntegrationTest` | **PASS** | `5/5` اختبارات (عند عزل متغيرات `.env` اليدوية المحلية). |
| `DiscoveryBackgroundProcessingTest` + `DiscoverySessionsAndCursorTest` + `ProductRankingAndAudienceAwareTest` | **PASS** | `14/14` اختباراً — ثبات الطوابير والجلسات والـ Cursor والترتيب العام. |

**المجموع الكلي لاختبارات الاكتشاف المنفذة:** **`39/39 PASS` (`341 assertions`) — `0 FAIL`**.

---

### ثانياً: التحقق الفعلي المعزول على MySQL/InnoDB (`version = 26.7.0`)
نُفِّذت Migration المرحلة 11B محلياً بنجاح (`783.89ms DONE`)، كما شُغِّل اختبار التحقق المعزول على قاعدة بيانات InnoDB مؤقتة مستقلة (`rwnaqk_v3_11b_verify` ثم حُذفت بالكامل في `finally` دون لمس بيانات العملاء الفعلية):

| الاختبار على MySQL/InnoDB الفعلي | الحالة | النتيجة الموثقة |
|---|---|---|
| **قيود `CHECK` (`brand_key <-> brand_id` و`audience`)** | **PASS** | رُفضت `4/4` إدخالات مخالفة (`brand_id=NULL, brand_key=5`، `brand_id=5, brand_key=0`، `brand_id=5, brand_key=7`، `audience='kids_invalid'`). |
| **ذرّية التراجع (`InnoDB Transaction Rollback`)** | **PASS** | عند إثارة استثناء وسط المعاملة: `surviving_long_rows = 0` و`surviving_recent_rows = 0`. |
| **التزامن الحقيقي متعدد العمليات (`4 Parallel OS Processes` على العميل نفسه)** | **PASS** | أطلقت `4` عمليات PHP متوازية `60` سياقاً على نفس `customer_id=1` في اللحظة نفسها؛ نجحت العمليات الأربع من المحاولة الأولى (`attempts = 1`، `0 deadlocks`) بفضل `SELECT ... FOR UPDATE` وترتيب المفاتيح الحتمي، واستقر العدد النهائي عند **`30` صفاً طويل المدى** و**`10` صفوف حديثة** بالضبط. |
| **سباق الخصوصية (`Opt-Out -> Re-Opt-In` مقابل دفعة `epoch=1` قديمة)** | **PASS** | حجزت عملية الخصوصية صف العميل بـ `FOR UPDATE` ورفعت `privacy_epoch` إلى `2` ثم أعادت `opt_out = false`؛ وعند دخول العامل بدفعة `epoch = 1` القديمة رُفضت فوراً (`stale_applied = false, rows_created = 0`). |

#### خطط التنفيذ الفعلية (`MySQL EXPLAIN` على `30,000` صف طويل المدى و`10,000` صف حديث)
1. **قراءة اهتمامات العميل الطويلة (`WHERE customer_id = 500`):**
   `Index lookup on customer_context_interests using PRIMARY (customer_id = 500) (cost=3.27 rows=30)`
2. **قراءة النية الحديثة النشطة (`WHERE customer_id = 500 AND expires_at > ...`):**
   `Index lookup on customer_recent_intents using PRIMARY (customer_id = 500) (cost=0.761 rows=10)`
3. **تنظيف النية الحديثة المنتهية (`WHERE expires_at < ... ORDER BY expires_at LIMIT 500`):**
   `Covering index range scan on customer_recent_intents using idx_cri_expires_at (cost=0.46)` — **مسح فهرس مُغطٍّ بالكامل دون `filesort` ودون قراءة صفحات البيانات!**
4. **تنظيف الاهتمامات الخاملة (`WHERE last_interaction_at < ... ORDER BY last_interaction_at LIMIT 500`):**
   `Covering index range scan on customer_context_interests using idx_cci_inactive_cleanup (cost=0.46)` — **مسح فهرس مُغطٍّ بالكامل دون `filesort`!**

#### القياس الفعلي لحجم البيانات والفهارس في InnoDB (`DATA_LENGTH` + `INDEX_LENGTH`)
تمت تعبئة **`1,000` عميل نشط بالحد الأقصى الكامل** في الجداول الثلاثة وتشغيل `ANALYZE TABLE` وقراءة `information_schema.TABLES`:

| الجدول | عدد الصفوف (`1,000` عميل بأقصى سعة) | `DATA_LENGTH` | `INDEX_LENGTH` | الإجمالي الفعلي (`1,000` عميل) | متوسط البايت/صف | إسقاط `10,000` عميل بأقصى سعة | إسقاط `50,000` عميل بأقصى سعة |
|---|---:|---:|---:|---:|---:|---:|---:|
| V2 `customer_interest_profiles` (`20+10`) | `30,000` | `4.52 MB` | `4.03 MB` | **`8.55 MB`** | `298.7 B` | `85.47 MB` | `427.34 MB` |
| V3 `customer_context_interests` (`30`) | `30,000` | `5.52 MB` | `5.03 MB` | **`10.55 MB`** | `368.6 B` | `105.47 MB` | `527.34 MB` |
| V3 `customer_recent_intents` (`10` سقف 24 ساعة)* | `10,000` | `1.52 MB` | `0.84 MB` | **`2.36 MB`** | `247.4 B` | `23.59 MB` | `117.97 MB` |

*\*ملاحظة تشغيلية مهمة:* جدول `customer_recent_intents` يحتفظ فقط بالعملاء النشطين خلال آخر **24 ساعة** بفضل التنظيف اليومي؛ لذا عند وجود `10,000` عميل مسجل ونسبة نشاط يومي `15%` (`1,500` عميل نشط يومياً)، لن يتجاوز حجم `customer_recent_intents` الفعلي **`~3.5 MB`**، وسيكون إجمالي تخزين V3 بعد انتهاء فترة الكتابة المزدوجة حوالي **`~109 MB` فقط لكل `10,000` عميل بكامل السعة القصوى** — وهو حجم محدود ومناسب تماماً لاستضافة Hostinger MySQL.

---

## 5. ما لم يُعدَّل في هذه المرحلة (التزاماً بالنطاق)

- **لم يُعدَّل** `GlobalRankingCalculator` أو أوزان الشعبية/الحداثة/التفاعل/الجودة.
- **لم يُعدَّل** `DiversityRankingService` (MMR) أو `ExplorationService`.
- **لم يُستبدل** `Seeded Shuffle` بـ `CRC32` بعد (مؤجل إلى Phase 11C كما نصت التوجيهات).
- **لم تُعدَّل** جدولة `discovery:dispatch-batches` (`everyFiveMinutes`) أو `DiscoveryCursorCodec` أو منطق قراءة الترتيب السياقي في `BehavioralPersonalizationService` (لا يزال يقرأ V2 حتى اعتماد Phase 11C).

---

## 6. متطلب جودة بيانات الكتالوج قبل تفعيل الترتيب السياقي (Phase 11C)

وفق نتائج تدقيق الكتالوج المحلي في Phase 11A:
- **`105` من أصل `138` منتجاً نشطاً (`76.1%`)** تُحَلّ حالياً بقيمة `target_audience = unknown` لأن **`2` فقط من أصل `55` تصنيفاً** يحملان قيمة `target_audience` مضبوطة، بينما يرث `136` منتجاً جمهوره من شجرة التصنيفات.
- **لم يتم تصنيف أي منتج عشوائياً** التزاماً بالتوجيهات.
- **التوصية التشغيلية قبل تفعيل `PRODUCT_CONTEXT_RANKING_ENABLED` في Phase 11C:** ضبط حقل «الجمهور المستهدف» (`male` / `female` / `unisex`) للتصنيفات الجذرية والرئيسية في لوحة الإدارة (بفضل وراثة `ProductAudienceResolver`، فإن ضبط بضعة تصنيفات جذرية سيغطي غالبية المنتجات تلقائياً دون تعديل يدوي لكل منتج).

---

## 7. خطة التراجع الآمن (`Rollback Plan`)

1. **تعطيل فوري بدون نشر كود:** إبقاء أو إعادة `PRODUCT_CONTEXT_COLLECTION_ENABLED=false` و`PRODUCT_RECENT_INTENT_ENABLED=false` يوقف فوراً أي قراءة أو كتابة على جدولي V3 مع استمرار مسار V2 دون أي تأثر.
2. **التراجع عن قاعدة البيانات محلياً عند الحاجة:** تنفيذ `php artisan migrate:rollback --path=Modules/Shop/database/migrations/2026_12_30_000002_create_customer_context_interest_tables.php` يحذف جدولي V3 الإضافيين فقط دون المساس بأي جدول من جداول V2 أو الطلبات أو العملاء.

---

## 8. أوامر حفظ نقطة الأساس والـ Commit في Git (للتنفيذ في PowerShell)

> **ملاحظة تقنية:** بيئة Sandbox الخاصة بأداة الأوامر تمنع الكتابة داخل مجلد `.git/` (`unable to write new index file` / `couldn't set refs/heads/...`). لم يُستخدم أي أمر مدمر ولم يُعدَّل تاريخ Git. لحفظ نقطة الأساس المستقرة (المراحل السابقة حتى 10D.1/11A) في Commit مستقل، تليها تغييرات Phase 11B في Commit مستقل ونظيف دون أي ملفات `.env` أو أسرار، نفّذ الأوامر التالية مباشرة في طرفية PowerShell المحلية:

### 1) مستودع الواجهة الخلفية (`rwnaqk-backend`)
```powershell
Set-Location "d:\project\laravel\app-rwnaqk\rwnaqk-backend"

# (أ) Commit 1 — حفظ نقطة الأساس المستقرة لما قبل Phase 11B (المراحل 2 إلى 10D.1)
git add `
  Modules/Customer/ `
  Modules/MenuBuilder/ `
  Modules/Shop/app/Action/ `
  Modules/Shop/app/Console/ `
  Modules/Shop/app/Http/Controllers/ActiveCustomersAdminController.php `
  Modules/Shop/app/Http/Controllers/CustomerInsightsAdminController.php `
  Modules/Shop/app/Http/Controllers/Api/DiscoveryPrivacyApiController.php `
  Modules/Shop/app/Http/Controllers/Api/ProductDiscoveryApiController.php `
  Modules/Shop/app/Http/Controllers/Api/WishlistApiController.php `
  Modules/Shop/app/Jobs/ `
  Modules/Shop/app/Models/ `
  Modules/Shop/app/Providers/ `
  Modules/Shop/app/Services/OrderFulfillmentService.php `
  Modules/Shop/app/Services/OrderWorkflowService.php `
  Modules/Shop/app/Services/Discovery/AudienceAwareRankingService.php `
  Modules/Shop/app/Services/Discovery/CustomerEngagementScoreCalculator.php `
  Modules/Shop/app/Services/Discovery/DiscoveryBacklogGuard.php `
  Modules/Shop/app/Services/Discovery/DiscoveryBatchDispatchService.php `
  Modules/Shop/app/Services/Discovery/DiscoveryCursorCodec.php `
  Modules/Shop/app/Services/Discovery/DiscoverySessionService.php `
  Modules/Shop/app/Services/Discovery/DiversityRankingService.php `
  Modules/Shop/app/Services/Discovery/ExplorationService.php `
  Modules/Shop/app/Services/Discovery/GlobalRankingCalculator.php `
  Modules/Shop/app/Services/Discovery/ProductDiscoveryGate.php `
  Modules/Shop/app/Services/Discovery/ProductRankingService.php `
  Modules/Shop/app/Services/Discovery/SnapshotCodec.php `
  Modules/Shop/config/ `
  Modules/Shop/database/migrations/2026_12_29_000002_create_discovery_tracking_tables.php `
  Modules/Shop/database/migrations/2026_12_29_000003_create_product_ranking_tables.php `
  Modules/Shop/database/migrations/2026_12_29_000004_create_product_discovery_sessions_table.php `
  Modules/Shop/database/migrations/2026_12_29_000005_create_customer_interest_profiles_table.php `
  Modules/Shop/database/migrations/2026_12_30_000001_create_customer_daily_engagement_table.php `
  Modules/Shop/lang/ `
  Modules/Shop/resources/assets/admin/ `
  Modules/Shop/routes/ `
  Modules/Shop/tests/Unit/ `
  Modules/Shop/tests/Feature/ActiveCustomersAnalyticsTest.php `
  Modules/Shop/tests/Feature/BehavioralPersonalizationRuntimeTest.php `
  Modules/Shop/tests/Feature/BehavioralPersonalizationTest.php `
  Modules/Shop/tests/Feature/CustomerDailyEngagementTest.php `
  Modules/Shop/tests/Feature/CustomerInsightsProfileTest.php `
  Modules/Shop/tests/Feature/DiscoveryBackgroundProcessingTest.php `
  Modules/Shop/tests/Feature/DiscoveryInteractionTrackingTest.php `
  Modules/Shop/tests/Feature/DiscoverySessionsAndCursorTest.php `
  Modules/Shop/tests/Feature/ProductDiscoveryIntegrationTest.php `
  Modules/Shop/tests/Feature/ProductRankingAndAudienceAwareTest.php `
  config/queue.php `
  database/seeders/Auth/PermissionRoleTableSeeder.php `
  public/build/

git commit -m "feat(discovery): checkpoint v2 discovery engine and phase 10 customer insights baseline"

# (ب) Commit 2 — حفظ تغييرات Phase 11B المستقلة
git add `
  config/discovery.php `
  routes/console.php `
  Modules/Shop/database/migrations/2026_12_30_000002_create_customer_context_interest_tables.php `
  Modules/Shop/app/Services/Discovery/ProductContextResolver.php `
  Modules/Shop/app/Services/Discovery/CustomerContextInterestService.php `
  Modules/Shop/app/Services/Discovery/ProductAudienceResolver.php `
  Modules/Shop/app/Services/Discovery/DiscoveryPrivacyService.php `
  Modules/Shop/app/Services/Discovery/DiscoveryPrincipalResolver.php `
  Modules/Shop/app/Services/Discovery/DiscoveryBatchIngestService.php `
  Modules/Shop/app/Services/Discovery/DiscoveryBatchAggregatorService.php `
  Modules/Shop/app/Services/Discovery/DiscoveryBusinessEventRecorder.php `
  Modules/Shop/app/Services/Discovery/CustomerInterestService.php `
  Modules/Shop/app/Services/Discovery/CustomerEngagementService.php `
  Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php `
  Modules/Shop/app/Services/Discovery/BehavioralPersonalizationService.php `
  Modules/Shop/app/Services/Discovery/DiscoveryMaintenanceService.php `
  Modules/Shop/app/Http/Controllers/Api/ProductEventsApiController.php `
  Modules/Shop/app/Http/Controllers/DiscoveryAdminStatusController.php `
  Modules/Shop/tests/Feature/CustomerContextInterestStorageTest.php

git commit -m "feat(discovery-v3): implement phase 11b contextual interest storage and atomic privacy epoch"
```

### 2) مستودع التطبيق والتقارير (`rwnaqk_frontend`)
```powershell
Set-Location "d:\project\laravel\app-rwnaqk\rwnaqk_frontend"

# (أ) Commit 1 — نقطة الأساس للتطبيق وتقارير المراحل حتى 11A
git commit -m "feat(discovery): checkpoint flutter discovery integration and phase 0-11a reports"

# (ب) Commit 2 — تقرير Phase 11B وتحديث سجل الحالة
git add PHASE_11B_CONTEXT_STORAGE_REPORT.md IMPLEMENTATION_STATUS.md
git commit -m "docs(discovery-v3): add phase 11b contextual storage verification report"
```
