# التوثيق الهندسي العميق لمحرك اكتشاف المنتجات — الواجهة الأمامية (Flutter / Frontend)

> **المشروع:** RWNAQK (`rwnaqk_frontend`)  
> **البنية الفعلية:** Flutter + **Riverpod 3** (لا تستخدم هذه الطبقة GetX أو BLoC)  
> **آخر تحديث:** 1 يناير 2027  
> **التوثيق المرتبط:**
> - [التوثيق العميق للباك اند (Phase-by-Phase)](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/docs/PRODUCT_DISCOVERY_BACKEND.md)
> - [المرجع العميق لجميع الإعدادات (94 + .env + Remote Config)](file:///d:/project/laravel/app-rwnaqk/rwnaqk-backend/docs/PRODUCT_DISCOVERY_SETTINGS.md)

---

## فهرس المحتويات

1. [المبادئ المعمارية وحماية الاستقرار](#1-المبادئ-المعمارية-وحماية-الاستقرار)
2. [خريطة الملفات والمسؤوليات الكاملة](#2-خريطة-الملفات-والمسؤوليات-الكاملة)
3. [مخطط دورة الحياة في التطبيق (Mermaid)](#3-مخطط-دورة-الحياة-في-التطبيق)
4. [إدارة الجلسات والتبديل الآمن بين Discovery وLegacy](#4-إدارة-الجلسات-والتبديل-الآمن-بين-discovery-وlegacy)
5. [أقسام الشاشة الرئيسية وشاشة التخفيضات السريعة](#5-أقسام-الشاشة-الرئيسية-وشاشة-التخفيضات-السريعة)
6. [طبقة تتبع التفاعلات (Telemetry Pipeline)](#6-طبقة-تتبع-التفاعلات-telemetry-pipeline)
7. [التكامل مع Firebase Remote Config](#7-التكامل-مع-firebase-remote-config)
8. [إعدادات خصوصية التخصيص في التطبيق](#8-إعدادات-خصوصية-التخصيص-في-التطبيق)
9. [طبقات الكاش والمفاتيح وملاحظات التزامن](#9-طبقات-الكاش-والمفاتيح-وملاحظات-التزامن)
10. [دليل التشخيص وتصحيح الأخطاء (Debugging Playbook)](#10-دليل-التشخيص-وتصحيح-الأخطاء)
11. [الاختبارات والتحقق](#11-الاختبارات-والتحقق)

---

## 1. المبادئ المعمارية وحماية الاستقرار

صُمِّمت طبقة Flutter لتكون **اختيارية بالكامل (Opt-in)** وغير حاجزة للواجهة ومقاومة لأعطال الشبكة:
1. **السلطة النهائية للخادم:** مفتاحا Firebase Remote Config يتحكمان في مبادرة التطبيق فقط؛ أي استجابة `HTTP 503` (`status: disabled`) توقف طلبات `/discover` وإرسال `/events` فوراً لمنع حلقات إعادة المحاولة.
2. **صفر خلط بين Cursor وOffset Pagination:** لا تُلحَق صفحة Offset بصفحة Cursor أبداً؛ أي تحوّل يعيد تصفير الجلسة والقائمة.
3. **حماية الطلبات المتداخلة (Stale Response Guard):** كل طلب يحمل `_requestSeq` و`CancelToken`؛ إذا ألغي الطلب أو سبقه طلب أحدث يُتجاهَل الرد تلقائياً.
4. **صفر مكتبات تتبع ثقيلة:** `ListingImpressionTracker` و`EngagedViewTimer` مكتوبان بـ Flutter/Dart نقي بدون `visibility_detector`.
5. **عزل الهويات:** تغيير `authSessionProvider.customerId` أو تسجيل الخروج يصفّر الجلسات ويمسح `DiscoveryEventBatchQueue` لمنع تسرب التفاعلات بين الحسابات أو الزائر.

---

## 2. خريطة الملفات والمسؤوليات الكاملة

| المسار | الدور الدقيق |
|---|---|
| `lib/modules/catalog/data/catalog_endpoints.dart` | نقاط النهاية: `products`, `productsDiscover`, `productEvents`, `customerPrivacyPersonalization`. |
| `lib/modules/catalog/data/discovery_products_repository.dart` | واجهة وتطبيق `IDiscoveryProductsRepository`: استدعاء `GET /api/v1/products/discover` وتحويل الاستجابة مع حالات `DiscoveryPageStatus` (`ok`, `disabled`, `expired`, `error`, ...). |
| `lib/modules/catalog/data/discovery_session_state.dart` | كائن حالة غير قابل للتعديل يدير `sessionId`, `nextCursor`, `hasMore`, `productIds`, `requestSeq` مع `beginFreshSession()`, `beginLoadMore()`, `applyFirstPage()`. |
| `lib/modules/catalog/data/discovery_event_batch_queue.dart` | طابور بالذاكرة محدود (`200` حدث، `24h` أقصى عمر) يحوّل الأحداث إلى `DiscoveryEventBatch` ثابتة `batch_id` (`25` حدثاً/دفعة) مع Backoff عشوائي. |
| `lib/modules/catalog/data/discovery_event_flusher.dart` | مُرسِل بالخلفية غير حاجز (`flushInterval=45s`, `strongSignalDebounce=4s`, `flushThreshold=25`) يتعامل مع أكواد HTTP `200/202/401/403/422/503`. |
| `lib/modules/catalog/data/engaged_view_timer.dart` | مؤقت زمن نشط فعلي (`8s`) يتوقف عند تغطية المسار أو خلفية التطبيق ويُطلق مرة واحدة فقط. |
| `lib/modules/catalog/widgets/listing_impression_tracker.dart` | راصد ظهور بالـ `RenderBox` (`minVisibleFraction = 0.5`, `minDwellDuration = 1s`)؛ يتجاهل بطاقات `cacheExtent` والتمرير السريع. |
| `lib/modules/catalog/providers/discovery_providers.dart` | مزودات Riverpod (`discoveryEnabledProvider`, `discoveryTelemetryEnabledProvider`, `discoveryEventQueueProvider`, `discoveryEventFlusherProvider`, `discoveryPrivacyProvider`, `discoverySessionProvider`). |
| `lib/modules/catalog/providers/catalog_providers.dart` | `ProductsListingNotifier` و`FlashSaleNotifier` (توجيه المسار، Fallback، إعادة التهيئة عند تبديل الحساب/Remote Config، وربط `recordImpression`). |
| `lib/modules/catalog/views/products_listing_view.dart` | ربط `ListingImpressionTracker`, السحب للتحديث (`forceRefresh: true`), وتسمية `most_popular` = «الأكثر شعبية». |
| `lib/modules/catalog/widgets/listing_controls_bar.dart` | تسمية `ListingSort.popular` = «الأكثر شعبية» و`ListingSort.relevance` = «مقترحة لك». |
| `lib/modules/catalog/views/product_details_view.dart` | إطلاق `product_viewed` وتشغيل `EngagedViewTimer` لـ `product_engaged_view`. |
| `lib/modules/catalog/controllers/flash_sale_service.dart` | تصفية صارمة على `p.hasDiscount` (بدون `p.isFlashSale || p.hasDiscount`). |
| `lib/modules/home/providers/home_providers.dart` | `HomeContentNotifier`, `HomeDiscoverTab`, `featuredOffers` (`p.hasDiscount`), و`onSeeAllMostPopular()`. |
| `lib/modules/home/widgets/home_discover_section.dart` | قسم «اكتشف منتجاتنا» (الأكثر شعبية / وصل حديثاً / اختيرت لك) ويعرض أول `8` عناصر. |
| `lib/modules/home/controllers/home_service.dart` | جلب `/api/v1/home/bootstrap` مع `If-None-Match` (`ETag`) ودعم `304 Not Modified`. |
| `lib/modules/home/data/home_local_cache.dart` | حفظ آخر Payload و`ETag` وطابع زمني داخل `SharedPreferences`. |
| `lib/modules/catalog/data/cache/catalog_cache_store.dart` | كاش LRU بالذاكرة لاستجابات `GET /api/v1/products?format=envelope` (TTL = `2` دقيقة، حد `40` نتيجة). |
| `lib/core/services/firebase/models/app_remote_config.dart` | ثوابت المفتاحين: `product_discovery_enabled` و`product_discovery_telemetry_enabled`. |
| `lib/modules/customer/views/settings_view.dart` | إزالة خيار «تخصيص الاكتشاف والترتيب» من قسم «السياسات والخصوصية». |

---

## 3. مخطط دورة الحياة في التطبيق

```mermaid
sequenceDiagram
    participant U as المستخدم
    participant S as ProductsListingScreen
    participant N as ProductsListingNotifier
    participant RC as Remote Config
    participant Q as EventQueue + Flusher
    participant API as Laravel API

    RC-->>N: product_discovery_enabled = true
    U->>S: فتح شاشة المنتجات (الترتيب الافتراضي: مقترحة لك)
    S->>N: initFromArgs()
    N->>N: _shouldUseDiscovery() == true
    N->>API: GET /api/v1/products/discover?limit=10
    alt 200 OK
        API-->>N: data + meta(session_id, next_cursor, has_more)
        N->>S: عرض البطاقات + TrackingKey(disc:sessionId:productId)
    else 503 disabled (خارج Canary أو معطل بالخادم)
        API-->>N: 503 disabled
        N->>N: _serverDiscoveryDisabled = true
        N->>API: Fallback -> GET /api/v1/products?format=envelope
    end
    U->>S: توقف أمام بطاقة (>=50% لمدة >=1s)
    S->>Q: enqueue(product_impression)
    U->>S: فتح منتج + بقاء فعلي >=8s
    S->>Q: enqueue(product_engaged_view, strong=true)
    Note over Q: debounce 4s لتجميع عدة إشارات في طلب واحد
    Q->>API: POST /api/v1/products/events (batch_id ثابت)
    API-->>Q: 202 accepted
    U->>S: سحب للتحديث (Pull-to-Refresh)
    N->>Q: unawaited(flusher.flushNow())
    N->>API: GET /api/v1/products/discover?limit=10&refresh=1
```

---

## 4. إدارة الجلسات والتبديل الآمن بين Discovery وLegacy

### 4.1 شروط التفعيل (`_shouldUseDiscovery()`)
يُستدعى `/api/v1/products/discover` **فقط** عند تحقق **كل** الشروط:
1. `_serverDiscoveryDisabled == false`
2. `discoveryEnabledProvider == true`
3. `discoveryPrivacyProvider.isOptedOut == false`
4. `_hasExplicitSort == false` (الترتيب الافتراضي `ListingSort.relevance` — «مقترحة لك»)
5. `state.searchQuery` فارغ
6. `state.isFlashSale != true`
7. `state.source` ليس واحداً من: `most_popular`, `top_products`, `flash_sale`, `new_items`, `search`
8. لا توجد فلاتر متقدمة غير مدعومة (أكثر من تصنيف/علامة، `selectedAttributes`، `discountOnly`، أو `priceRange > 0`)

### 4.2 المستمعون (`ref.listen`) وإعادة التهيئة التلقائية
في `ProductsListingNotifier.build()`:
- **تغيير الحساب (`authSessionProvider.customerId`):** يصفّر `_serverDiscoveryDisabled` ويمسح الجلسة ويعيد التحميل (`showSkeleton: true`).
- **تغيير `discoveryEnabledProvider` (Remote Config):** يصفّر `_serverDiscoveryDisabled` والجلسة ويعيد التحميل.
- **تغيير `discoveryPrivacyProvider.isOptedOut`:** يصفّر الجلسة ويعيد التحميل فوراً.

### 4.3 السحب للتحديث (`refreshList(forceRefresh: true)`)
في وضع Discovery:
1. يرسل `unawaited(flusher.flushNow())` بالتوازي (لا يحجز انتظار القائمة أبداً).
2. يطلب `/api/v1/products/discover?refresh=1`.
3. يحترم استجابة الخادم (`session_reused`, `refresh_rate_limited`) في حال تجاوز `min_refresh_interval_seconds`.
4. يزيل أي تكرار للبطاقات عبر `Set<String> seen`.

---

## 5. أقسام الشاشة الرئيسية وشاشة التخفيضات السريعة

| القسم / الشاشة | آلية الجلب | الفلترة والترتيب | التسمية المعروضة |
|---|---|---|---|
| **عروض مميزة** (`HomeFeaturedOffersSection`) | `home/bootstrap` → `flash_sale` | صارمة على `p.hasDiscount` فقط؛ مرتّبة حسب اهتمام العميل للقراءة فقط عند تفعيل الاكتشاف. | عروض مميزة |
| **اختيرت لك** (`HomeDiscoverTab.justForYou`) | `home/bootstrap` → `just_for_you` | يظهر التبويب فقط عند عودة قائمة غير فارغة من الخادم (للقراءة فقط). | اختيرت لك |
| **الأكثر شعبية** (`HomeDiscoverTab.mostPopular`) | `home/bootstrap` → `popular_items`؛ وزر «عرض الكل» يطلب `GET /api/v1/products?format=envelope&limit=10&page=1&sort=popular&category_facets_mode=roots` | ترتيب عالمي لكل العملاء: مبيعات ← `popularity_score` ← `real_interest_score` ← `engagement_score` ← `base_score`. | **الأكثر شعبية** (تم توحيدها في الشاشة الرئيسية وقائمة المنتجات وزر الترتيب). |
| **وصل حديثاً** (`HomeDiscoverTab.newItems`) | `home/bootstrap` → `new_items` | الأحدث أولاً (`products.id DESC`). | وصل حديثاً |
| **شاشة التخفيضات السريعة** (`FlashSaleScreen`) | `FlashSaleNotifier` | الترتيب الافتراضي `ListingSort.relevance` («مقترحة لك» عبر `discover?has_discount=1` عند غياب الفلاتر المتقدمة)، مع إبقاء `ListingSort.discountHigh` («الأعلى خصماً»). يفلتر بصرامة على `p.hasDiscount`. | تخفيضات سريعة |

---

## 6. طبقة تتبع التفاعلات (Telemetry Pipeline)

### 6.1 الأحداث الخمسة المرسلة من العميل
```dart
enum DiscoveryClientEventType {
  impression('product_impression'),       // ListingImpressionTracker: >=50% مرئي لمدة >=1s
  viewed('product_viewed'),               // فتح شاشة تفاصيل المنتج
  engagedView('product_engaged_view'),    // EngagedViewTimer: 8s زمن فعلي نشط (strong signal)
  addedToCart('product_added_to_cart'),   // strong signal (منخفضة الثقة على الخادم)
  removedFromCart('product_removed_from_cart'), // strong signal
}
```

### 6.2 حالات استجابة `POST /api/v1/products/events` داخل `DiscoveryEventFlusher`
| كود HTTP | `status` | تصرّف `DiscoveryEventFlusher` |
|---|---|---|
| `200` / `202` | `duplicate` / `accepted` / `opted_out` | `markBatchAccepted(batchId)` وتصفير Backoff. |
| `503` | `disabled` | `_serverDisabled = true`، إيقاف المؤقتات (`_cancelTimers()`). |
| `401` / `403` | — | `_authPaused = true`، إيقاف المؤقتات حتى تتجدد الجلسة. |
| `422` | `invalid` | إسقاط الدفعة غير الصالحة فقط (`markBatchAccepted`) حتى لا تسدّ الدفعات اللاحقة. |
| `429` / `5xx` / خطأ شبكة | — | `recordBatchFailure(batchId)` مع Backoff متصاعد (`5s → 5m`) وتثبيت `batchId` نفسه. |

### 6.3 سلوك دورة الحياة (`setAppInForeground`)
- عند انتقال التطبيق للخلفية: تتوقف مؤقتات `DiscoveryEventFlusher` فوراً، ويتوقف `EngagedViewTimer` و`ListingImpressionTracker` (`_cancelDwell()`).
- عند العودة للمقدمة (`resumed`): يُستأنف `EngagedViewTimer` من حيث توقف بدون مضاعفة الزمن، وتُستأنف مؤقتات Flusher فقط إذا لم يكن الخادم أو المصادقة متوقفين.

---

## 7. التكامل مع Firebase Remote Config

المفتاحان في `lib/core/services/firebase/models/app_remote_config.dart`:
- `product_discovery_enabled` (افتراضي آمن `false`)
- `product_discovery_telemetry_enabled` (افتراضي آمن `false`)

**مسار التحديث:** عند جلب وتفعيل Remote Config يتحدّث كل من `discoveryEnabledProvider` و`discoveryTelemetryEnabledProvider`؛ فيُعاد ضبط `ProductsListingNotifier` و`DiscoveryEventBatchQueue` و`DiscoveryEventFlusher` تلقائياً.

---

## 8. إعدادات خصوصية التخصيص في التطبيق

- تمت إزالة خيار **«تخصيص الاكتشاف والترتيب»** (`SwitchListTile.adaptive`) من `lib/modules/customer/views/settings_view.dart`.
- تم جعل `DiscoveryPrivacyNotifier.setOptOut(bool)` يُرجع `false` دون تنفيذ طلب `PUT`، ما يُبقي `isOptedOut = false` دائماً داخل التطبيق.
- *(ملاحظة: يجب مواءمة نص **سياسة الخصوصية** وبيانات متجري Apple/Google Play مع هذا السلوك.)*

---

## 9. طبقات الكاش والمفاتيح وملاحظات التزامن

1. **`HomeLocalCache` (`SharedPreferences`):**
   - المفاتيح: `home_bootstrap_etag`, `home_bootstrap_payload`, `home_bootstrap_timestamp`.
   - الصلاحية القصوى: `homeCacheMaxAgeHours` من Remote Config.
   - يعرض البيانات المخزنة فوراً (`onCached`) ثم يتحقق عبر `If-None-Match` (`304 Not Modified`).
2. **`CatalogCacheStore` (بالذاكرة فقط، LRU):**
   - TTL للتصنيفات: `10` دقائق | العلامات: `15` دقيقة | المغلفات (`envelopes`): **`2` دقيقة** (حد `40`) | تفاصيل المنتج: `5` دقائق (حد `30`).
   - صيغة المفتاح `envelopeKey`: تدمج `page, limit, sort, minPrice, maxPrice, categoryId, categoryIds, brandIds, attributes, inStock, minDiscount, maxDiscount, skipFacets, search, isFeatured, isFlashSale, categoryFacetsMode`.
3. **ملاحظة التزامن المعروفة:**
   - سحب للتحديث في الشاشة الرئيسية (`refreshHome()`) لا يُفرغ `CatalogCacheStore` في الذاكرة.
   - على الخادم، `popular_items` مخزّن حتى `6` ساعات بينما `products?sort=popular` ينتهي كل `2` دقيقة. لذلك عند تعديل البيانات أو الخوارزمية قد يلزم السحب للتحديث في الشاشتين.

---

## 10. دليل التشخيص وتصحيح الأخطاء

في وضع `kDebugMode` تظهر اللوق التالية تلقائياً (بدون PII أو Tokens):
- `[Discovery] OK session=... items=... hasMore=... reused=... refresh=... rateLimited=...`
- `[Discovery] Bypassed source=... sort=... explicitSort=... enabled=... serverDisabled=...`
- `[Discovery] Fallback to legacy API status=...`
- `[DiscoveryFlusher] started (interval=45s, threshold=25, buffered=...)`
- `[DiscoveryFlusher] sending batch=... events=... attempt=... path=/api/v1/products/events`
- `[DiscoveryFlusher] response http=202 status=accepted batch=...`
- `[DiscoveryFlusher] paused: server disabled (503)`

**أكثر أسباب عدم وصول الدفعات شيوعاً:**
1. `product_discovery_telemetry_enabled` غير منشور أو `false` في Firebase Remote Config الحي.
2. `flags.events_enabled` أو `flags.event_processing_enabled` معطل في لوحة الإدارة أو `.env`.
3. الطلب بلا جلسة عميل أو `X-Guest-Token` → `401` وتوقف `DiscoveryEventFlusher`.
4. العميل `#3` لديه `personalization_opt_out = true` محفوظة على الخادم → `202 opted_out` مع `accepted_count: 0`.

---

## 11. الاختبارات والتحقق

```powershell
# تحليل الملفات الأساسية
flutter analyze `
  lib/modules/catalog/providers/discovery_providers.dart `
  lib/modules/catalog/providers/catalog_providers.dart `
  lib/modules/catalog/views/products_listing_view.dart `
  lib/modules/catalog/widgets/listing_controls_bar.dart `
  lib/modules/customer/views/settings_view.dart

# تشغيل اختبارات التكامل والوحدة
flutter test test/modules/catalog/discovery_integration_test.dart
flutter test test/flash_sale_view_test.dart
```

*(ملاحظة معروفة: اختبار `test/modules/catalog/widgets/products_listing_ux_test.dart` به خطأ ترجمة سابق في `_FakeListingRepo.getProductsWithFacets` لغياب المعامل `categoryIds` من الموك.)*
