# RWNAQK Intelligent Product Discovery V3.0 — Phase 11A Read-only Context Audit

**تاريخ التدقيق:** 30 ديسمبر 2026  
**المرحلة:** `Phase 11A — Read-only System Audit`  
**الحالة:** مكتمل للقراءة فقط — **صفر تعديلات على الكود المصدري أو قاعدة البيانات أو Migrations أو إعدادات البيئة**  
**المستودعات المدققة:**
- Backend & Admin (`Laravel + React/Inertia`): `d:\project\laravel\app-rwnaqk\rwnaqk-backend` (الفرع: `feature/product-discovery`، آخر Commit أساس: `0b84acb`)
- Mobile (`Flutter + Riverpod 3`): `d:\project\laravel\app-rwnaqk\rwnaqk_frontend` (الفرع: `feature/product-discovery`، آخر Commit أساس: `2ab7821`)

---

## 1. حالة المستودعات وGit والاختبارات القائمة

### 1.1 حالة Git الفعلية (دون لمس أي ملف)
- **`rwnaqk-backend` (`feature/product-discovery`):**
  - نقطة الأساس الملتزم بها: `0b84acb feat(shop): implement product target audience system`.
  - تغييرات المراحل `2` حتى `10D.1` (بما فيها تصحيحات فصل الصلاحيات `view_customer_engagement` و`view_customer_interests` و`view_orders` وإزالة `view_product` كبديل، وأمرا `discovery:sync-permissions` و`discovery:reconcile-purchases`، وتعديلات واجهات الإدارة) موجودة في شجرة العمل المحلية ولم تُدمج في Commits بعد.
  - **ملاحظة نظافة مستودع:** يوجد ملف فارغ/عارض غير متتبع باسم `count())` في جذر `rwnaqk-backend` من جلسة سابقة؛ لم يُحذف التزاماً بقيود القراءة فقط في `11A`، ويُوصى بحذفه بعد اعتمادك.
- **`rwnaqk_frontend` (`feature/product-discovery`):**
  - نقطة الأساس: `2ab7821 Merge pull request #7 from Za1nw/cloudflare-worker`.
  - ملفات ربط الاكتشاف (`discovery_providers.dart`, `discovery_event_batch_queue.dart`, `discovery_event_flusher.dart`, `discovery_products_repository.dart`, `discovery_session_state.dart`, `engaged_view_timer.dart`, `listing_impression_tracker.dart`) وتقارير المراحل موجودة محلياً في شجرة العمل.
- **بيئة قاعدة البيانات المحلية المفحوصة (قراءة فقط — صفر بيانات عملاء شخصية مطبوعة):**
  - المحرك: MariaDB/MySQL `26.7.0` (`127.0.0.1:3306`, قاعدة `rwnaqk`).

---

## 2. خريطة المسار الفعلي الحالي (من Flutter حتى التخصيص ولوحة الإدارة)

| الطبقة / المكون | الملف الفعلي وأرقام الأسطر | الدور الفعلي في الكود الحالي |
|---|---|---|
| **إعدادات وحدود الاكتشاف** | [config/discovery.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/config/discovery.php#L15-L209) | جميع الـ Flags الافتراضية `false` (`L15–L25`)؛ TTL منع التكرار `48h` (`L68`)؛ TTL الجلسة `60m` (`L175`)؛ حدود الاهتمامات `20` تصنيفاً و`10` علامات (`L188–L189`)؛ شرائح `tiers` (`L202–L208`). |
| **بوابة Canary / Rollout** | [ProductDiscoveryGate.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductDiscoveryGate.php#L15-L44) | يتحقق من `discovery_enabled` ثم `canary_customer_ids` ثم `rollout_percent`؛ السلطة النهائية للخادم. |
| **هوية المتصفح وبصمة Dedup** | [DiscoveryPrincipalResolver.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryPrincipalResolver.php#L22-L82) | يقرأ `$request->user('sanctum') ?? $request->user()` (`L27`) أو `X-Guest-Token` (`L48`)، ويشتق نطاقاً معتماً `c:<hmac>` أو `g:<hmac>` ومفتاح `BINARY(32)` خام لـ `event_key` (`L66–L69`). |
| **استقبال دفعات التفاعل** | [ProductEventsApiController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/Api/ProductEventsApiController.php#L27-L100) + [DiscoveryBatchIngestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchIngestService.php#L30-L184) | يرفض الأحداث التجارية من العميل (`L85`)، يتحقق من نافذة `occurred_at` (`-24h..+5m`، `L99`)، ويحفظ `customer_id` مؤقتاً داخل `payload` (`L129–L131`). |
| **الجدولة وسحب الدفعات** | [routes/console.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/routes/console.php#L43-L53) + [DiscoveryBatchDispatchService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchDispatchService.php#L20-L99) | يعمل **`everyFiveMinutes()`**، ويحجز ذرياً حتى `20` دفعة فقط في كل تشغيلة (`L50–L51`) ويرسل معرفاتها إلى `AggregateDiscoveryBatchesJob`. |
| **التجميع وتحديث الاهتمامات** | [DiscoveryBatchAggregatorService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchAggregatorService.php#L32-L226) (`applyInterestEvents` `L357–L416`) | يطبق Dedup داخل الدفعة وعبر `discovery_event_dedup_keys` (`L99–L116`)، يحدّث `product_daily_metrics` و`customer_daily_engagement` و`CustomerInterestService`، ثم يفرغ `payload = null` (`L210–L213`). |
| **الأحداث التجارية الموثوقة** | [DiscoveryBusinessEventRecorder.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBusinessEventRecorder.php#L30-L250) + [WishlistApiController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/Api/WishlistApiController.php) | يسجل المفضلة والمشتريات المرتبطة بالتسليم الفعلي عبر `discovery_business_markers`. |
| **تخزين وقراءة الاهتمامات V2** | [CustomerInterestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CustomerInterestService.php#L42-L318) | يخزن صفاً منفصلاً للتصنيف وصفاً منفصلاً للعلامة (`L88–L106`) مع تلاشي أسي كسول بنصف عمر `30` يوماً (`L139–L142`). |
| **حل الجمهور المستهدف والوراثة** | [ProductAudienceResolver.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductAudienceResolver.php#L63-L310) + [AudienceAwareRankingService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/AudienceAwareRankingService.php#L50-L129) | يحمّل شجرة التصنيفات النشطة دفعة واحدة `toBase()` (`L291–L310`) ويحل وراثة الجمهور وتعارضاته بدقة دون استعلامات N+1. |
| **الترتيب العام والتخصيص V2** | [GlobalRankingCalculator.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/GlobalRankingCalculator.php#L54-L245) + [BehavioralPersonalizationService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/BehavioralPersonalizationService.php#L44-L334) | يقرأ `base_score` المحسوب مسبقاً (`35/25/25/15`) ويمزجه مع `AudienceScore` و`PersonalScore`. |
| **الاستكشاف والتنويع والجلسات** | [ProductDiscoveryService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php#L49-L368) + [ExplorationService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ExplorationService.php#L39-L170) + [DiversityRankingService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiversityRankingService.php#L44-L179) + [DiscoverySessionService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoverySessionService.php#L60-L250) | يمزج الحصص `50/20/20/10`، يطبق Two-Stage MMR على أول `200` مرشح، ويحفظ لقطة مضغوطة `pack_gz` مع Cursor موقّع. |
| **الخصوصية وحذف الحساب** | [DiscoveryPrivacyService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryPrivacyService.php#L26-L65) + [PurgeEphemeralCustomerDataStage.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Customer/app/Pipelines/AccountDeletion/PurgeEphemeralCustomerDataStage.php#L20-L23) | يحذف الاهتمامات والنشاط اليومي ويبطل الجلسات النشطة عند `opt-out` أو حذف الحساب. |
| **تطبيق Flutter (Riverpod 3)** | [discovery_providers.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/providers/discovery_providers.dart#L16-L273) + [catalog_providers.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/providers/catalog_providers.dart#L377-L560) + [discovery_event_flusher.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/data/discovery_event_flusher.dart#L21-L91) | يربط Remote Config (`false` افتراضياً)، يفرغ الطابور كل `45s` أو عند `25` حدثاً، ويعيد ضبط الجلسة المحلية عند `refreshList()` أو تبديل الهوية. |
| **لوحة الإدارة (React/Inertia)** | [DiscoveryAdminStatusController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/DiscoveryAdminStatusController.php), [ActiveCustomersAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/ActiveCustomersAdminController.php), [CustomerInsightsAdminController.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Http/Controllers/CustomerInsightsAdminController.php) | تحليلات القراءة فقط ومعاينة التوصيات (`previewForCustomer`) بصلاحيات مفصولة على الخادم. |

---

## 3. الأسباب الجذرية المثبتة لعدم دقة التخصيص وتأخره في V2

كشف فحص الكود الفعلي ومخطط الكتالوج المحلي عن **6 أسباب جذرية مترابطة** (و3 ثغرات جانبية) تفسر بدقة كل سلوك غير دقيق لوحظ في V2:

### السبب الجذري 1: تسرب العلامة التجارية الكامل (`Brand Spillover`) ومفارقة عدم الرتابة
- **الدليل في الكود:** [BehavioralPersonalizationService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/BehavioralPersonalizationService.php#L278-L282) (ومطابقتها في `computeProductPersonalScore` `L329–L334`):
  ```php
  if ($catNorm > 0.0 && $brandNorm > 0.0) {
      $personalScore = min(100.0, 0.65 * $catNorm + 0.35 * $brandNorm);
  } else {
      $personalScore = min(100.0, max($catNorm, $brandNorm));
  }
  ```
- **الأثر الفعلي:**
  1. إذا تفاعل العميل مع **(ساعات رجالية، علامة B)** فقط، تصبح `brandNorm(B) = 100`. عند تقييم **(أحذية نسائية، علامة B)** تكون `catNorm = 0`، فيتجاوز الشرط الأول ويسقط في `max(0, 100) = 100.0` (تعزيز شخصي كامل `100%` لمنتج نسائي غير ذي صلة إطلاقاً!).
  2. **مفارقة حسابية إضافية:** لو تصفح العميل تصنيفاً ثانياً باهتمام خفيف (`catNorm = 20`) مع نفس العلامة `B` (`brandNorm = 100`)، يدخل الشرط الأول فيحصل على `0.65×20 + 0.35×100 = 48.0` — أي **أقل من التصنيف الذي لم يزره إطلاقاً (`100.0`)**!

### السبب الجذري 2: تفكيك السياق إلى أبعاد مستقلة (`Crossed Contexts`)
- **الدليل في الكود والمخطط:** جدول `customer_interest_profiles` ([2026_12_29_000005_create_customer_interest_profiles_table.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/database/migrations/2026_12_29_000005_create_customer_interest_profiles_table.php#L15-L25)) يخزن `(customer_id, interest_type, interest_id)` فقط دون ربط التصنيف بالعلامة أو الجمهور.
- **الأثر الفعلي:** عميل تفاعل مع **(عطور نسائية، علامة Y)** للهدية ومع **(ساعات رجالية، علامة B)** لنفسه، يُسجَّل له: `categories = {عطور نسائية، ساعات رجالية}` و`brands = {Y, B}` بلا جمهور. عند الترتيب تحصل **(عطور رجالية، علامة B)** و**(ساعات نسائية، علامة B)** على `PersonalScore = 100` رغم أن العميل لم يهتم بأي منهما.

### السبب الجذري 3: اختيار التصنيف الأب الجذري العام بدلاً من التصنيف الفرعي الأدق في `85.4%` من الكتالوج!
- **الدليل من فحص الكتالوج المحلي الفعلي (قراءة فقط):**
  - إجمالي المنتجات النشطة: **`138`** منتجاً (`137` منها مرتبطة بتصنيفات، و`136` مرتبطة بعلامة تجارية).
  - عدد المنتجات التي تملك `products.primary_category_id IS NOT NULL`: **`0` من `138` (`0%`)**!
  - شجرة التصنيفات النشطة (`55` تصنيفاً): `8` جذور (عمق `0`)، `36` فرعاً (عمق `1`)، `11` فرعاً دقيقاً (عمق `2`).
  - **`118` من أصل `137` منتجاً (`86.1%`)** مربوطة في `product_category_mappings` بالتصنيف الأب والتصنيف الابن معاً!
  - في [DiscoveryBatchAggregatorService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBatchAggregatorService.php#L385-L393) و[DiscoveryBusinessEventRecorder.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBusinessEventRecorder.php#L236-L238)، يتم اختيار التصنيف الاحتياطي عبر `->orderBy('pcm.category_id')` (الأصغر رقماً = الأب الجذري الأقدم!). وفي `BehavioralPersonalizationService.php:267` يؤخذ `$row['category_ids'][0]` بلا ترتيب عمق!
  - أثبت الفحص المباشر أنه في **`117` من أصل `137` منتجاً (`85.4%`)** يكون أقل `category_id` هو **الأب الجذري العام** وليس الفرع الدقيق!
  - **المفاجأة الإيجابية الحاسمة لـ V3:** عند استبعاد أي تصنيف مرفق يكون أباً (`ancestor`) لتصنيف آخر مرفق بنفس المنتج، فإن **`137` من أصل `137` منتجاً (`100.0%`، صفر تعارض فروع!)** تؤول إلى **تصنيف ورقي (`leaf`) وحيد غير ملتبس**!

### السبب الجذري 4: مضاعفة `total_signals` (`×2`) وترقية العميل مبكراً إلى شريحة `rich` (`50%`)
- **الدليل في الكود:** في [CustomerInterestService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/CustomerInterestService.php#L88-L106)، الحدث الواحد على منتج له تصنيف وعلامة يزيد `signal_count` بمقدار `+1` في صف التصنيف و`+1` في صف العلامة. ثم في `getDecayedProfile()` (`L155`) يُجمع `$totalSignals += (int) $row->signal_count` عبر الجدول كله!
- **الأثر الفعلي:** `6` تفاعلات فقط تنتج `total_signals = 12`، فتُفعّل شريحة `rich` (`personal = 0.50` في `BehavioralPersonalizationService.php:60`) بضعف السرعة المقصودة، مما يضخم أي تسرب علامة تجارية فوراً.

### السبب الجذري 5: تغطية الجمهور الفعلي + غياب النية الآنية (`Recent Intent`) وتعارض جنس الحساب
- **الدليل من الكتالوج والكود:**
  - `2` فقط من أصل `55` تصنيفاً و`0` من `138` منتجاً تحمل حالياً `target_audience` صريحاً؛ وبالتالي يُحل `105 / 138` (`76.1%`) إلى `unknown`، و`27` إلى `female`، و`6` إلى `male`.
  - لا توجد طبقة نية حديثة (`Recent Intent` بنصف عمر قصير `30m`) تميز بين اهتمام العميل التاريخي ونيته في الجلسة الحالية (مثل شراء هدية نسائية من حساب رجالي).
  - وزن `audience = 0.05` في `BehavioralPersonalizationService` يعتمد دائماً على جنس الحساب الثابت ولا ينخفض عند وجود نية تسوق آنية قوية موجهة للجمهور الآخر.

### السبب الجذري 6: فجوة التجربة اللحظية — إعادة استخدام اللقطة القديمة (`60m`) حتى عند السحب للتحديث (`Pull-to-Refresh`)!
- **الدليل الكامل لسلسلة التأخير:**
  1. **تجميع Flutter:** `DiscoveryEventFlusher` يرسل كل **`45` ثانية** أو عند **`25` حدثاً** ([discovery_event_flusher.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/data/discovery_event_flusher.dart#L21-L22)).
  2. **تأخير الجدولة الخلفية:** `discovery:dispatch-batches` مجدول **`everyFiveMinutes()`** ([routes/console.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/routes/console.php#L51)) ويسحب مجموعة واحدة فقط (`20` دفعة كحد أقصى) في كل دورة (`0–300` ثانية انتظار).
  3. **خلل إعادة استخدام اللقطة عند التحديث الصريح:** عندما يسحب المستخدم الشاشة للتحديث في Flutter (`refreshList(forceRefresh: true)` في [catalog_providers.dart](file:///d:/project/laravel/app-rwnaqk/rwnaqk_frontend/lib/modules/catalog/providers/catalog_providers.dart#L378-L391))، يصفر التطبيق `discoverySessionId` محلياً ويرسل `GET /api/v1/products/discover` بدون `discovery_session_id`. فيقوم [ProductDiscoveryService::discover()](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php#L271-L357) بحساب الترتيب الجديد بالكامل، **ثم** يستدعي [DiscoverySessionService::createOrReuseSession()](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoverySessionService.php#L75-L93) التي تجد الجلسة السابقة غير منتهية (`expires_at > now`, TTL = `60` دقيقة) **فتتجاهل الترتيب الجديد المحسوب للتو وتعيد نفس `ordered_product_ids` القديمة المجمدة**!

### ثغرات برمجية إضافية رُصدت أثناء التدقيق (لإغلاقها في 11B/11D بعد الاعتماد)
1. **فقدان اهتمام الشراء المؤكد:** في [DiscoveryBusinessEventRecorder.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryBusinessEventRecorder.php#L50-L56)، المتغير `$customerId` مفقود من `use (...)` الخاص بمعاملة `DB::transaction`، فلا يصل إلى السطر `L106` ولا يُسجَّل حدث `product_purchased` في ملف اهتمامات العميل.
2. **عدم ربط تنظيف الاهتمامات الخاملة (`90d`):** الدالة `CustomerInterestService::pruneInactiveProfiles()` موجودة (`L184`) لكنها غير مستدعاة داخل [DiscoveryMaintenanceService::pruneExpiredData()](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryMaintenanceService.php#L65-L94).
3. **سباق `Opt-out` ثم `Re-opt-in` مع الدفعات المعلقة:** عند `setPersonalizationOptOut(true)` ([DiscoveryPrivacyService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/DiscoveryPrivacyService.php#L26-L43)) تُحذف الجداول فوراً، لكن الدفعات المقبولة سابقاً في `discovery_event_batches` تظل تحمل `customer_id` داخل `payload`. لو أعاد العميل التفعيل (`opt-in`) قبل معالجة تلك الدفعة القديمة، ستُطبَّق أحداث ما قبل الحذف! الحل الجذري في `11B`: تخزين عداد/ختم `privacy_epoch` داخل `user_setting` وتمريره مع الدفعة، ورفض بناء الاهتمامات لأي حدث أقدم من `privacy_reset_at` / `privacy_epoch` الحالي.

---

## 4. إثبات رقمي مقارن على بيانات اصطناعية (V2 الفعلي مقابل V3 المقترح)

أُجري اختبار محاكاة معزول تماماً في الذاكرة (دون لمس المستودع أو قاعدة البيانات) باستخدام الفئات الفعلية `ProductAudienceResolver` و`AudienceAwareRankingService` و`ExplorationService` و`DiversityRankingService`، مع تثبيت `GlobalScore = 60.0` لجميع المنتجات و`seed = 'audit-v3-fixed-seed'` وشريحة `rich` (`g=0.45, a=0.05, p=0.50`):

### السيناريو 1: عميل ذكر تفاعل فقط مع «ساعات رجالية — علامة B» (`score=15, conf=1.0`)

| المنتج المرشح | الجمهور الفعلي | `Personal` V2 | `Relevance` V2 | ترتيب V2 بعد MMR | `Personal` V3 | `Relevance` V3 | ترتيب V3 بعد MMR |
|---|---|---:|---:|---:|---:|---:|---:|
| **#101 ساعة رجالية (علامة B)** *(تطابق تام)* | `male` | `100.0` | `82.00` | `#6` | **`100.0`** | **`82.00`** | **`#1`** |
| **#102 ساعة رجالية (علامة X)** *(نفس التصنيف والجمهور)* | `male` | `100.0` | `82.00` | `#1` | **`80.0`** | **`72.00`** | **`#2`** |
| **#105 نظارة رجالية (علامة B)** *(تصنيف شقيق رجالي)* | `male` | `100.0` | `82.00` | `#3` | **`35.0`** | **`49.50`** | **`#3`** |
| **#107 عطر رجالي (علامة B)** *(قسم مختلف — تسرب علامة)* | `male` | **`100.0` ❌** | **`82.00` ❌** | **`#2` ❌** | **`0.0` ✅** | **`32.00` ✅** | `#5` |
| **#103 حذاء نسائي (علامة B)** *(تسرب علامة + جنس متعارض)* | `female` | **`100.0` ❌** | **`77.00` ❌** | **`#5` ❌** | **`0.0` ✅** | **`27.00` ✅** | `#8` |
| **#104 ساعة نسائية (علامة B)** *(جمهور متعارض)* | `female` | **`100.0` ❌** | **`77.00` ❌** | `#8` | **`0.0` ✅** | **`27.00` ✅** | `#10` |
| **#110 حذاء نسائي (علامة X)** *(غير مرتبط)* | `female` | `0.0` | `27.00` | `#9` | `0.0` | `27.00` | `#6` |

> **النتيجة المثبتة:** في V2 تساوت العطور الرجالية B والنظارات الرجالية B والساعة الرجالية X مع الساعة الرجالية B (`82.00`)، وحصل الحذاء النسائي B على `PersonalScore = 100` (`Relevance = 77.00`) وقفز للمرتبة `#5`! أما في V3 فكان `brand-only leakage = 0.0` تماماً، وتصدرت الساعة الرجالية B (`82.0`) ثم الساعة الرجالية X (`72.0`) ثم الشقيق الرجالي (`49.5`).

### السيناريو 2: عدم خلط السياقات (`Crossed Contexts`)
عميل تفاعل مع **(عطور نسائية، علامة Y)** ومع **(ساعات رجالية، علامة B)**:
- **في V2:** حصل المنتج المختلط **(عطر رجالي، علامة B — #107)** على `PersonalScore = 100.0` (`Relevance = 82.00`)، وحصلت **(ساعة نسائية، علامة B — #104)** على `PersonalScore = 100.0` (`Relevance = 77.00`)!
- **في V3:** حصل السياقان الحقيقيان `#101` و`#106` على `PersonalScore = 100.0`، بينما حصل التركيبان المختلقان `#107` (عطر رجالي B) و`#104` (ساعة نسائية B) على **`PersonalScore = 0.0`**!

### السيناريو 3: النية الآنية لشراء هدية (`Recent Intent` مقابل التاريخ وجنس الحساب)
عميل ذكر تاريخه **(ساعات رجالية، علامة B)** يتصفح الآن بنشاط **(حقائب نسائية، علامة Y)** (`beta = 0.55`, `conf = 0.85`):
- **في V3:** تصفير وزن `audience` الثابت تلقائياً لحماية نية التسوق الآنية رفع **(حقيبة نسائية Y — #109)** إلى المرتبة **`#2`** مباشرةً (`S = 68.0`, `Relevance = 48.70`) إلى جانب اهتمامه التاريخي بالساعات الرجالية (`#1` بـ `52.50`) دون محو تاريخه ودون عقوبة جنس الحساب.

---

## 5. تصميم المخطط المحدود النمو (Schema) وميزانية التخزين على InnoDB

### 5.1 حل مشكلة `NULL` في المفتاح الفريد المركب دون الإخلال بسلامة الكتالوج
في MySQL/InnoDB يسمح `UNIQUE(customer_id, category_id, brand_id, audience)` بتكرار الصفوف عندما يكون `brand_id IS NULL`. لتجنب استخدام `brand_id = 0` وهمي يكسر `FOREIGN KEY` مستقبلاً، نوصي بالتصميم النظيف التالي:
- عمود مفتاح سياقي مُطبّع غير قابل للفراغ:
  - `brand_key BIGINT UNSIGNED NOT NULL DEFAULT 0` (يُساوي `brand_id` عند وجوده و`0` عند غيابه) + إبقاء `brand_id BIGINT UNSIGNED NULL` كعمود مرجعي نظيف متوافق مع `brands.id`!
  - `audience VARCHAR(16) NOT NULL` (`'male' | 'female' | 'unisex' | 'unknown'`).
  - `category_id BIGINT UNSIGNED NOT NULL` (باشتراط وجود تصنيف ورقي/أساسي صالح؛ إن غاب التصنيف تماماً لا يُنشأ سياق شخصي واسع).
- **المفتاح الأساسي الفريد (Clustered PK على InnoDB — يوفر فهرساً ثانوياً كاملاً!):**
  `PRIMARY KEY (customer_id, category_id, brand_key, audience)`

### 5.2 الجدولان المقترحان لـ Phase 11B (بعد موافقتك)
1. **`customer_context_interests` (طويل الأمد — سقف `30` سياقاً/عميل، نصف عمر `30` يوماً، تنظيف خامل `90` يوماً):**
   - الأعمدة: `customer_id`, `category_id`, `brand_key`, `brand_id` (nullable), `audience`, `interest_score DECIMAL(8,4)`, `confidence DECIMAL(5,4)`, `signal_count INT UNSIGNED`, `signal_types_mask TINYINT UNSIGNED`, `privacy_epoch INT UNSIGNED DEFAULT 1`, `last_interaction_at TIMESTAMP`, `updated_at TIMESTAMP`.
   - الفهارس:
     - `PRIMARY KEY (customer_id, category_id, brand_key, audience)` (يخدم القراءة الفورية لكل عميل والـ Upsert الذري).
     - `INDEX idx_cci_last_interaction (last_interaction_at)` (للتنظيف المتدرج `LIMIT 500` بلا فحص شامل).
2. **`customer_recent_intents` (قصير الأمد — سقف `10` سياقات/عميل إجمالاً، نصف عمر `30` دقيقة، TTL أقصى `24` ساعة):**
   - نفس المفتاح الأساسي `(customer_id, category_id, brand_key, audience)` + `intent_score DECIMAL(8,4)`, `signal_count SMALLINT UNSIGNED`, `signal_types_mask TINYINT UNSIGNED`, `privacy_epoch INT UNSIGNED DEFAULT 1`, `last_interaction_at TIMESTAMP`, `expires_at TIMESTAMP`, `updated_at TIMESTAMP`.
   - الفهارس:
     - `PRIMARY KEY (customer_id, category_id, brand_key, audience)`
     - `INDEX idx_cri_expires_at (expires_at)`
   - **حارس الحداثة الصارم:** لا يُكتب الحدث في `customer_recent_intents` إلا إذا كان `occurred_at >= now - 2 hours` (الأحداث المتأخرة في الطابور تحدّث الطويل الأمد بتلاشيها الصحيح ولا تُنشئ نية آنية زائفة!).

### 5.3 ميزانية التخزين الإجمالية المقدرة على MySQL/InnoDB (شاملة صفحة B-Tree والـ Overhead)
بمتوسط واقعي على InnoDB قدره ~`190 bytes/row` شاملاً ترويسة السجل والفهرس الثانوي وعامل امتلاء الصفحات:

| عدد العملاء النشطين | `customer_context_interests` (≤30/عميل) | `customer_recent_intents` (بافتراض 20% نشطين آخر 24س × 10) | `customer_interest_profiles` V2 (أثناء Dual-Write المؤقت) | `product_discovery_sessions` (نشطة) | الإجمالي التقريبي لطبقة التخصيص والجلسات |
|---:|---:|---:|---:|---:|---:|
| **1,000** | `5.4 MiB` | `0.4 MiB` | `4.8 MiB` | `1.5 MiB` | **`~12.1 MiB`** |
| **10,000** | `54.4 MiB` | `3.6 MiB` | `48.0 MiB` | `12.0 MiB` | **`~118.0 MiB`** |
| **100,000** | `543.6 MiB` | `36.2 MiB` | *(يُوقف Dual-Write قبل هذا الحجم)* | `60.0 MiB` | **`~639.8 MiB`** |

*(وهو ضمن حدود آمنة جداً لاستضافة Hostinger MySQL، خصوصاً أن الكتالوج الفعلي الحالي `138` منتجاً).*

---

## 6. حماية الأداء (`1k–5k` منتج) وخطة تقليص زمن ظهور الاهتمام (`Freshness`)

### 6.1 لماذا بلغ إنشاء الجلسة عند `5,000` منتج `p95 = 1,002ms` سابقاً وكيف نحميه `< 800ms` في V3؟
بتحليل [ProductDiscoveryService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ProductDiscoveryService.php#L271-L357) و[ExplorationService.php](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/Modules/Shop/app/Services/Discovery/ExplorationService.php#L75):
1. **فحص إعادة استخدام الجلسة متأخر (`L350` بدلاً من `L270`):** كان المحرك يحسب الترتيب كاملاً حتى عندما يقرر `createOrReuseSession` إعادة استخدام لقطة صالحة! نقل فحص الجلسة إلى بداية `discover()` يخفض طلبات إعادة الاستخدام بدون `session_id` من `1,002ms` إلى **`~65ms`**.
2. **استعلام `loadRecentImpressions($ids)` (`L493–L516`) على مسار `GET`:** ينفذ `3` استعلامات `SUM(impressions_count) ... GROUP BY product_id` مع `5,000` معامل `IN (?, ?, ...)` في كل إنشاء جلسة! نقل مجموع ظهورات آخر 30 يوماً كعمود محسوب مسبقاً في `product_ranking_scores` (يُحدَّث كل 15 دقيقة مع `recalculateDirty`) يزيل أثقل استعلام تجميعي من مسار `GET` تماماً!
3. **`5,000` استدعاء `hash('sha256', ...)` داخل حلقة PHP (`ExplorationService.php:177`):** استبدالها بـ `crc32()` حتمي سريع في الذاكرة + خريطة مطابقة سياقية مسبقة (`<= 40` سياقاً للعميل، تعقيد `O(N × K)` في الذاكرة بلا أي استعلام إضافي لكل منتج) يبقي تكلفة مطابقة V3 أقل من `~8ms` لـ `5,000` منتج!

### 6.2 خطة زمن توفر الاهتمام (`End-to-End Freshness`) المقترحة
للوصول إلى هدف **`p95 ≤ 2 دقيقة`** بأمان دون انتظار `GET` للـ Queue ودون إنشاء Job لكل مشاهدة:
1. **جدولة السحب الخلفي (`routes/console.php`):** رفع `discovery:dispatch-batches` من `everyFiveMinutes()` إلى **`everyMinute()->withoutOverlapping()`** مع حلقة داخلية محدودة بسقف زمني آمن (مثلاً حتى `5` مجموعات × `20` دفعة = `100` دفعة في الدقيقة عند وجود تراكم، وصفر رسائل Queue عند خلو الجدول).
2. **تحسين Flusher في Flutter:** الإبقاء على المؤقت الدوري `45s` للتصفح العادي، مع إرسال دفعة فورية غير حاجزة (`debounced 3s–5s`) عند إشارة نية قوية (`product_engaged_view` أو `product_added_to_cart`) أو عند عودة المستخدم لشاشة القائمة وسحبه للتحديث (`flushNow()` قبل طلب `discover` بمهلة قصيرة غير معطِّلة مثلاً `400ms` max).
3. **بروتوكول `refresh=1` منضبط للجلسات:**
   - أثناء التمرير العادي (`cursor` موجود): تبقى الجلسة مستقرة `100%` بلا إعادة ترتيب.
   - عند السحب الصريح للتحديث (`Pull-to-Refresh`): يرسل Flutter `refresh=1`، فيستبدل `DiscoverySessionService` الجلسة إذا مرّ عليها حد أدنى آمن ضد الإساءة (مثلاً `min_refresh_interval_seconds = 10s`) أو إذا تغيّر `last_profile_updated_at` للعميل بعد `session.created_at`! وبذلك يرى العميل أثر تفاعلاته فور تطبيقها بدلاً من الانتظار `60` دقيقة!

---

## 7. القرارات المطلوبة لاعتماد المالك قبل بدء Phase 11B

نرجو مراجعة واعتماد القرارات السبعة التالية:

1. **إستراتيجية `Dual-Write` المؤقتة:**
   - **التوصية:** تفعيل الكتابة المزدوجة إلى `customer_interest_profiles` (V2) و`customer_context_interests` + `customer_recent_intents` (V3) خلف `PRODUCT_CONTEXT_COLLECTION_ENABLED=false` خلال مرحلتي `11B–11E` فقط للمقارنة والتراجع الفوري، مع إيقاف كتابة V2 بعد اعتماد `11F`.
2. **تمثيل المفتاح السياقي وحل التصنيف الأساسي الفعلي:**
   - **التوصية:** اعتماد `PRIMARY KEY (customer_id, category_id, brand_key, audience)` مع `brand_key = COALESCE(brand_id, 0)` وإبقاء `brand_id NULLABLE`، واعتماد خوارزمية **أعمق تصنيف ورقي غير أب لتصنيف آخر مرفق (`Deepest Non-Ancestor Leaf`)** عند غياب `primary_category_id` (والتي أثبت التدقيق أنها تحل `137/137` منتجاً في الكتالوج الحالي بنسبة `100%` دون التباس).
3. **نموذج وحدود النية الآنية (`Recent Intent`):**
   - **التوصية:** جدول `customer_recent_intents` بحد أقصى `10` سياقات/عميل، نصف عمر `30` دقيقة، TTL `24` ساعة، وحارس `occurred_at >= now - 2h`، مع وزن مزج `beta ∈ [0, 0.65]` يبدأ من `0` لحدث منفرد عابر ويرتفع تدريجياً مع تعدد الإشارات الحديثة المقصودة، وتصفير وزن `audience` الثابت للحساب عندما تتجه نية حديثة بثقة `>= 0.50` للجمهور المقابل.
4. **مصادر الإشارات في V3.0:**
   - **التوصية:** الاكتفاء في `11B–11D` بتفاعلات المنتجات المعتمدة (`viewed`, `engaged_view`, `favorited`, `unfavorited`, `added_to_cart` مخفض الثقة `0.5`, `purchased` المؤكد بعد إصلاح `$customerId` في `DiscoveryBusinessEventRecorder`) + سياق `category_id` / `brand_id` الممرر في طلب العرض الحالي فقط، **دون** تخزين نصوص البحث الخام أو إضافة تتبع لكل نقرة تنقل.
5. **سقف التوقيت وتحديث الجلسة (`Freshness & Refresh`):**
   - **التوصية:** تحويل `discovery:dispatch-batches` في `11D` إلى `everyMinute()`، ودعم تحديث اللقطة عند `refresh=1` الصريح إذا وُجد تحديث أحدث في ملف العميل (مع حد حماية `10` ثوانٍ لمنع إغراق الخادم).
6. **منع سباق `Opt-out` / حذف الحساب (`Privacy Epoch`):**
   - **التوصية:** زيادة عداد `privacy_epoch` (وحفظ `privacy_reset_at`) داخل `customers.user_setting` عند كل `opt-out`، وتضمين `privacy_epoch` في الـ `payload` المؤقت، بحيث ترفض المعالجة الخلفية تحديث ملف العميل من أي دفعة تحمل `privacy_epoch` أقدم حتى لو أعاد العميل التفعيل لاحقاً.
7. **حماية أداء `5,000` منتج (`< 800ms`):**
   - **التوصية:** نقل فحص إعادة استخدام الجلسة إلى ما قبل تحميل المرشحين، وحفظ مجموع ظهورات آخر 30 يوماً مسبقاً في `product_ranking_scores` (أو استعلام واحد مجمع خفيف بلا `IN (2000 IDs)` مقطعة) في المرحلة المناسبة بعد الاعتماد.

---

## 8. سجل الفجوات المفتوحة ومصفوفة حالة المرحلة 11A

### 8.1 الفجوات المفتوحة (مسجلة بأمانة — لم يُعلَن إغلاقها)
- **Phase 9C (الإطلاق التدريجي الإنتاجي):** غير منفذة؛ جميع مفاتيح الإنتاج غير مفعلة، ولم يُتحقق بعد من إصدار MySQL الفعلي على Hostinger مقابل حاوية الاختبار المحلية (`26.7.0`).
- **أداء `5,000` منتج الحالي في V2:** `p95 = 1,002.11 ms` (يتجاوز هدف `800ms` إلى حين تطبيق تحسينات القسم 6.1 المعتمدة).
- **تغطية `target_audience` و`primary_category_id` في بيانات الكتالوج المحلية:** `0 / 138` منتجاً بـ `primary_category_id` صريح، و`105 / 138` منتجاً بجمهور `unknown` لأن تصنيفين فقط من `55` يحملان `target_audience` حالياً (يُعالج تشغيلياً من لوحة الإدارة الموجودة من Phase 1 + خوارزمية التصنيف الورقي في V3).
- **خلل `$customerId` في `DiscoveryBusinessEventRecorder.php:50`** وعدم استدعاء `pruneInactiveProfiles()` في `DiscoveryMaintenanceService.php:65`: مسجلان للإصلاح فور الموافقة على `Phase 11B`.
- **Phase 10E (نظام الخصومات والكوبونات):** موقوفة بأمر المالك حتى إشعار آخر.
- **الملف غير المتتبع `count())`** في جذر `rwnaqk-backend`: يُنظف عند السماح بالتعديل.

### 8.2 مصفوفة التحقق لمرحلة Phase 11A
| البند | الحالة | الدليل |
|---|---|---|
| فحص `git status` والفرع والتقارير دون لمس الكود | **PASS** | `feature/product-discovery` في المستودعين؛ صفر ملفات مصدرية معدلة في `11A`. |
| تدقيق مسارات وأسطر الترتيب والتخصيص والخصوصية والجلسات وFlutter والإدارة | **PASS** | موثق بالكامل في القسمين 2 و3. |
| فحص المخطط وشجرة التصنيفات الفعلية وتغطية الجمهور دون كشف بيانات العملاء | **PASS** | `138` منتجاً، `55` تصنيفاً، إثبات حل `137/137` (`100%`) لتصنيف ورقي وحيد. |
| إعادة إنتاج مشكلة تسرب العلامة وخلط السياقات رقمياً (V2 مقابل V3 قبل وبعد MMR) | **PASS** | محاكاة معزولة في الذاكرة ثبتت خفض `brand spillover` من `100.0` إلى `0.0`. |
| قياس ضغط HTTP جديد على `5k/10k` منتج أثناء `11A` | **NOT EXECUTED** | التزاماً بقيود القراءة فقط وعدم إدخال بيانات اصطناعية في قاعدة البيانات المحلية الحالية؛ اعتُمدت أرقام القياس الموثقة في `FINAL_PERFORMANCE_OPTIMIZATION_REPORT.md`. |
