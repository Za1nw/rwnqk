# Phase 0 — Read-only System Audit Report (`RWNAQK Product Discovery Engine`)

**تاريخ التدقيق:** 29 ديسمبر 2026  
**الحالة:** Awaiting approval (قراءة فقط — لم يُعدل أي كود، ولم تُنفذ Migrations، ولم يُمسّ الإنتاج أو أي إعدادات).  
**النطاق المفحوص فعلياً:**
- Backend & Admin: `d:\project\laravel\app-rwnaqk\rwnaqk-backend`
- Flutter App: `d:\project\laravel\app-rwnaqk\rwnaqk_frontend`

> [!IMPORTANT]
> **اكتشاف حاسم يختلف عن فرضية الطلب والخطة:**  
> تطبيق Flutter في `rwnaqk_frontend` **لم يعد يستخدم GetX فعلياً**؛ بل هو مهاجَر ومبني حالياً على **`flutter_riverpod: ^3.5.0`** (`pubspec.yaml:49`) مع راوتر أصلي `AppRouter` (`onGenerateRoute`)، ولا توجد أي حزمة `get` في `pubspec.yaml` أو أي استيراد `package:get/` داخل `lib/`. الإشارات المتبقية إلى GetX توجد فقط في قواعد `.agents/rules` والتعليقات القديمة.  
> **يُرجى تأكيد اعتماد Riverpod 3 (الحالة الفعلية للكود) قبل الانتقال إلى Phase 1.**

---

## 1. البنية الحالية الفعلية (مدعومة بمسارات الملفات وأرقام الأسطر)

### 1.1 Laravel Backend (`rwnaqk-backend`)
- **الإصدارات الفعلية (`composer.json` / `composer.lock`):**
  - PHP `^8.3` (`composer.json:12`) — ملاحظة: `Dockerfile` مبني على `php:8.5-apache`.
  - `laravel/framework`: `v13.45.0` (`composer.json:16`: `^13.7`)
  - `laravel/sanctum`: `v4.5.0` (`composer.json:17`)
  - `laravel/fortify`: `v1.44.0` (`composer.json:15`)
  - `nwidart/laravel-modules`: `v12.0.6` (`composer.json:22`)
  - `inertiajs/inertia-laravel`: `v3.8.0` (`composer.json:13`)
  - `spatie/laravel-medialibrary`: `11.23.15` (`composer.json:24`)
  - `spatie/laravel-permission`: `8.5.2` (`composer.json:25`)
  - `spatie/laravel-translatable`: `6.15.0` (`composer.json:26`)
- **الموديلات المفعّلة (`modules_statuses.json:1-17`):**
  - مفعّلة: `Language`, `Auth`, `MenuBuilder`, `Shop`, `Logistic`, `Geo`, `Inventory`, `Customer`, `Wallet`, `User`, `Settings`, `Courier`, `GetawaySms`, `Notification`.
  - معطّلة: `Blog`.
- **الحراس والمصادقة (`config/auth.php:42-55`):**
  - `web` → `App\Models\User`
  - `customer` → `Modules\Customer\Models\Customer`
  - `courier` → `Modules\Courier\Models\Courier`
  - كلا `User` (`app/Models/User.php:51`) و`Customer` (`Modules/Customer/app/Models/Customer.php:27`) يستخدمان `HasApiTokens` (Sanctum).

### 1.2 قاعدة البيانات والجداول والعلاقات والفهارس

#### أ) الكتالوج: المنتجات، التصنيفات، العلامات، المتغيرات، المخزون
| الجدول | الملف المصدر | الأعمدة المهمة للخطة | الفهارس / القيود | ملاحظات فنية / فجوات |
|---|---|---|---|---|
| `products` | `Modules/Shop/database/migrations/2026_02_20_190742_create_products_table.php:12-76` + تعديلات `2026_09_05_000009:45-54`, `2026_09_15_000001`, `2026_11_18_000001`, `2026_11_24_000001`, `2026_12_15_000001`, `2026_12_21_190000` | `id`, `share_code` (UNIQUE), `name`, `slug` (UNIQUE), `search_text`, `brand_id`, `unit_id`, `min_price`, `max_price`, `cost_price`, `discount_value`, `discount_type`, `discount_start_at`, `discount_end_at`, `stock_qty`, `total_sale_count`, `status` (bool), `is_featured`, `is_flash_sale`, `has_variation`, `created_at`, `deleted_at` | `['status','brand_id']`, `['status','is_featured']`, `idx_products_status_featured_price`, `idx_products_status_min_price` | **لا يوجد عمود `published_at`** (`scopePublished` يفحص `status=true` فقط في `Product.php:231-234`). **لا يوجد تصنيف أساسي `primary_category_id`**. **خطأ Cast**: `total_sale_count` نوعه `unsignedBigInteger` لكنه معرّف `'decimal:2'` في `Product.php:95`. |
| `product_categories` | `2026_02_20_190806_create_product_categories_table.php:15-50` | `id`, `name`, `slug` (UNIQUE), `parent_id` (indexed، بلا FK), `sorting_order_level`, `is_featured`, `is_top`, `total_sale_count`, `status`, `deleted_at` | `['parent_id','status']` | شجرة عبر `parent_id` (بلا عمود `depth` أو `path`). لا يوجد `target_audience`. |
| `product_category_mappings` | `2026_02_20_191214_create_product_category_mappings_table.php:15-31` | `product_id`, `category_id`, `deleted_at` | UNIQUE `['product_id','category_id']` | **لا يوجد عمود `is_primary`** لحسم تعارض الجمهور بين تصنيفات المنتج المتعددة. |
| `brands` | `2026_02_20_190833_create_brands_table.php:15-31` + `2026_12_18_172001:18-20` | `id`, `name`, `slug`, `status`, `availability_scope` (`global`), `deleted_at` | `name`, `slug` UNIQUE, `status` | يدعم `product_category_brands` (`restrictOnDelete`). |
| `variations` / `variation_values` | `2026_02_20_190951`, `2026_02_20_191034`, `2026_12_18_172001`, `2026_12_27_000002` | `type`, `availability_scope`, `usage_type`, `is_required`, `is_filterable`, `product_id` (nullable) | UNIQUE `['variation_id','value']`, `variation_values_var_product_idx` | بنية مرنة وجيدة للـ Quality/Filters. |
| `product_variations` | `2026_02_20_191132` + `2026_09_15_000001` | `product_id`, `variation_key`, `sku` (UNIQUE), `price`, `cost_price`, `deleted_at` | UNIQUE `['product_id','variation_key']`, `sku` | الموديل `ProductVariation.php` **لا يستخدم `SoftDeletes` trait** رغم وجود العمود بالجدول. |
| `product_variation_stocks` | `2026_02_20_191108` + `2026_09_05_000009:36-41` | `product_variation_id`, `location_id`, `stock_qty` | UNIQUE `['product_variation_id','location_id']`, `idx_pv_stocks_variation_stock` | جاهز لفحص التوفر الفعلي في المتغيرات. |

#### ب) المستخدمون والعملاء وبيانات الجنس والزوار
| الجدول | الملف المصدر | حقل `gender` / الهوية | ملاحظات |
|---|---|---|---|
| `users` | `database/migrations/0001_01_01_000000_create_users_table.php:14-48` | `enum('male','female')->nullable()` (السطر 28) | بلا Cast في `User::casts()` (`app/Models/User.php:118-127`). |
| `customers` | `Modules/Customer/database/migrations/2026_12_07_000001_create_customers_table.php:11-30` | `string('gender', 16)->nullable()` (السطر 20) | **حقل نصي حر بلا قيد DB أو Cast** في `Customer.php:131-143`. يجب تطبيع القيم قبل استخدامها في `AudienceScore`. |
| الزوار (`guest_token`) | `wishlist`, `carts`, `orders`, `order_groups` | `string` nullable indexed | في Flutter يُولد UUID v4 ويُخزن تحت `'guest_wishlist_token'` في `SharedPreferences` (`guest_token_storage.dart:5-39`). |

#### ج) المفضلة والسلة والطلبات والمرتجعات
- **`wishlist`** (`2026_02_20_191508` + `2026_12_07_000003:11-19`): يضم `user_id`, `customer_id` (FK→`customers`), `guest_token`, `product_id`, `deleted_at`. فريدة: `['user_id','product_id']` و`['customer_id','product_id']`.
- **`carts`** (`2026_02_20_191438:14-33`): يضم `user_id`, `guest_token`, `product_id`, `product_variation_id`, `qty`. **لا يحتوي على `customer_id`** ولا يوجد له CRUD API فعلي (السلة في التطبيق Client-side).
- **`order_groups`** (`2026_02_20_191631` + `2026_12_01_000001/2` + `2026_12_07_000002`): يضم `customer_id`, `user_id`, `guest_token`, `payment_status`, `receipt_status`, `delivery_coordination_status`.
- **`orders`** (`2026_02_20_191647` + فهارس `2026_09_05_000002/9` + `2026_12_01_000001/2` + `2026_12_07_000002`): يضم `delivery_status` (`OrderDeliveryStatus`: 13 حالة)، `payment_status` (`OrderPaymentStatus`: `unpaid`, `paid`, `refund_pending`, `refunded`, `failed`). **لا يوجد عمود `completed_at` صريح**.
- **`order_items`** (`2026_02_20_191705` + `2026_09_05_000009:27-33` + `2026_12_14_000003`): يضم `order_id`, `product_variation_id`, `qty`, `unit_price`, `total_price`, `is_refunded`. **لا يوجد `product_id` مباشر** (يُسترجع عبر `productVariation`). الموديل `OrderItem.php` يفتقر لـ `SoftDeletes` trait.
- **`order_fulfillment_items`** (`2026_12_14_000003:32-52` + `2026_12_26_000008:11-21`): يتتبع `ordered_quantity`, `delivered_quantity`, `rejected_before_delivery_quantity`, `returned_quantity`, `reverse_return_status`, `reverse_returned_at`, `restocked_at`. ممتاز كمصدر دقيق لعكس المبيعات (`product_purchase_reversed`).
- **`order_updates`** (`2026_02_20_191725:14-31`): سجل انتقال الحالات (`status_from`, `status_to`, `actor_type`, `actor_id`).

#### د) التحليلات وتتبع الأحداث الموجودة حالياً
- **لا توجد أي جداول** لتتبع المشاهدات أو الانطباعات (`impressions`/`views`/`events`/`daily_metrics`) في قاعدة البيانات.
- الأعمدة الإحصائية الوحيدة هي `products.total_sale_count` و`product_categories.total_sale_count`، **ولا يوجد أي كود في `Modules/` يحدّثهما أو يزيدهما** (تتم قراءتهما فقط).
- يوجد `product_reviews` (`rating` 1–5، `is_approved`) ويمكن استغلاله كإشارة ثانوية أو معيار في `Quality`.

### 1.3 واجهات الـ API والبحث والفلاتر والترتيب وPagination والـ Caching
- **المسارات (`Modules/Shop/routes/api.php:17-91`):**
  - عامة: `GET home/bootstrap`, `banners`, `collections`, `collections/{slug}`, `categories`, `categories/{id}/ancestors`, `brands`, `products`, `products/suggestions`, `products/{id}`, `products/{id}/reviews`, `public/products/{shareCode}`.
  - مفضلة (`customer/wishlist`, `account.type:customer,guest`): `GET /`, `count`, `ids`, `POST /`, `toggle`, `DELETE {productId}`, `sync`.
  - عميل مصادق (`auth:sanctum`, `account.type:customer`): `PUT customer/cart/reminder`, `POST customer/cart/quote`, `POST customer/cart/validate-coupon`, `POST products/{id}/reviews`, ومسارات الطلبات والإيصالات.
  - داخلي (`routes/api.php:13-20`): `POST v1/internal/queue/consume`.
- **آلية التوجيه في `ProductApiController::index()` (`Modules/Shop/app/Http/Controllers/Api/ProductApiController.php:37-109`):**
  - يستخدم `DynamicFilterService` عند وجود فلاتر أو `sort !== 'newest'` أو `format=envelope` أو الهيدر `X-Filter-Engine` (السطور 45–48).
  - بدون ذلك يرجع إلى `ProductRepository::getPublishedPaginated()` (السطور 88–109).
- **معايير الفلاتر (`FilterCriteriaDTO.php:20-37, 132-232`):**
  - بحث (`q` أو `search`)، تصنيف (`category_id`/`category_ids[]` + `include_descendants=true`)، علامة (`brand_id`/`brand_ids[]`)، `is_flash_sale`, `is_featured`, `in_stock`, `attributes[attr_id][]` (مع مطابقة same-SKU في `DynamicFilterService.php:202-227`)، السعر (`EffectivePriceCalculator::sqlExpression()`)، الخصم، `skip_facets`, `category_facets_mode`.
- **الترتيب الافتراضي:** `newest` (`orderBy('products.id', 'desc')`) في `FilterCriteriaDTO.php:70,212` و`ProductRepository.php:209-212`. وعند البحث دون sort صريح يتحول إلى `relevance` (`DynamicFilterService.php:272-273`).
- **تباين Pagination:** المسار غير المفلتر يعتمد `per_page=10` (`ProductApiController.php:88`) بينما محرك الفلاتر يعتمد `20` (`FilterCriteriaDTO.php:17-18`) وبحد أقصى `50` لكليهما.
- **الـ Caching:** `CatalogCacheService.php` و`HomeCacheService.php` يعتمدان Version-Keyed Caching متوافق مع `CACHE_STORE=database` (بلا حاجة لـ Redis أو `Cache::tags`). و`HomeApiController.php:23-74` يدعم `ETag` و`304 Not Modified`.
- **نقاط ربط الأحداث الموثوقة (Authoritative Hook Points):**
  - المفضلة: مباشرة داخل `WishlistApiController.php` (`store:274-284`, `toggle:207-222`, `destroy:311-320`, `sync:349-399`) — **لا يوجد Service/Action مستقل**.
  - السلة: `SyncCartReminderAction.php:18-46` (`PUT customer/cart/reminder`) و`CartApiController::quote()` (`:34-48`) فقط.
  - إنشاء الطلب: `CustomerOrderService::createOrder()` (`Modules/Shop/app/Services/CustomerOrderService.php:66-721`) داخل `DB::transaction` (السطر 265).
  - انتقالات الطلب/الإلغاء/الاسترجاع/الرد: المركز الوحيد الموثوق هو `Modules/Shop/app/Services/OrderWorkflowService.php` (`confirmOrder:179`, `cancelByCustomer:320`, `cancelByAdmin:403`, `updateStatusByAdmin:775`, `deliverOrderByCourier:1344`, `completeHubOrderDelivery:1283`, `completeClusterDelivery:1408`, `markOrderReturnedByCourier:1446`, `applyCancellationEffectsLocked:2344`).

### 1.4 Cloudflare Queues وWorker وConsumer وOutbox وScheduler وCloud Run
- **الإعدادات (`config/queue.php:27, 103-156`):**
  - الافتراضي `QUEUE_CONNECTION=database`.
  - تعريف جاهز لـ `cloudflare` (`enabled=false` افتراضياً، `signature_format='v1_newline'`, `signature_tolerance=300`, `lease_seconds=120`, `outbox_fallback=true`, `after_commit=true`).
  - Allowlist صارم `cloudflare_security.allowed_jobs` يحتوي حالياً 9 وظائف فقط.
- **التحقق الأمني HMAC (`CloudflareQueueSignatureVerifier.php` + `VerifyCloudflareQueueSignature.php`):**
  - صيغة `v1_newline` (fail-closed) على 6 أجزاء مفصولة بـ `\n`.
  - هيدرز: `X-Queue-Timestamp`, `X-Queue-Nonce`, `X-Queue-Signature: v1=<hex>`.
  - `hash_equals` + منع إعادة التشغيل (`Cache::add()` — fail-closed `503` إذا تعطل الكاش).
- **عقد Consumer (`QueueConsumerController.php`):**
  - `204` (`ACK`): نجاح / مكرر مكتمل / فشل دائم مسجّل في `failed_jobs`.
  - `409` (`retry`, `Retry-After: 10`): مقفل حالياً.
  - `422` (`reject`): حمولة غير صالحة أو Job خارج allowlist.
  - `503` (`retry`): `release()` أو استثناء مؤقت.
- **Idempotency وOutbox:**
  - `QueueIdempotencyService.php`: جدول `cloudflare_queue_executions` مع `UNIQUE(job_id)` وCAS lease.
  - `CloudflareQueueOutboxService.php`: جدول `cloudflare_queue_outbox` (`insertOrIgnore`)، استرجاع `sending` العالقة بعد `300s`، حد 5 محاولات مع exponential backoff (سقف 30 دقيقة).
  - أوامر CLI: `queue:cloudflare-outbox-flush` (غير مجدول عمداً الآن، `FlushCloudflareQueueOutboxCommand.php:14`) و`queue:cloudflare-prune`.
- **Laravel Scheduler (`routes/console.php:1-36`):**
  - `queue:work` معطّل (السطور 11–13).
  - المجدول فعلياً: `temporary-images:prune` (كل ساعة)، `shop:release-expired-order-reservations` (`dispatchSync` كل 15 د)، `customer:process-pending-account-deletions` (كل 15 د).
- **الاستضافة (`Dockerfile`, `docker/entrypoint.sh`, `docker/api-only.htaccess`, `docs/cloudflare-queue-integration.md`):**
  - إعدادات **Cloud Run (`rwnqk`)** موجودة فعلياً (`php:8.5-apache`, API-only `/api/v1`).
  - **لا توجد أي إعدادات أو ملفات Hostinger داخل المستودع المفحوص**.
  - عوائق التكامل المتبقية الموثقة في `docs/cloudflare-queue-integration.md:363-384`: `CLOUDFLARE_QUEUE_ID`, Secret Manager IAM, ترحيل `2026_12_28_000001_create_cloudflare_queue_tables.php`, اختبار E2E.
  - إعدادات الـ Worker التجريبي (`docs/cloudflare-queue-test-worker/wrangler.toml:13-20`): `max_batch_size=1`, `max_concurrency=2`, `max_retries=3`, `retry_delay=30`, DLQ `rwnqk-queue-test-dlq`.

### 1.5 لوحة الإدارة (Admin Panel)
- مبنية بـ **Inertia.js + React + TypeScript** (لا يوجد Filament) تحت `Modules/Shop/resources/assets/admin/`.
- المسارات في `Modules/Shop/routes/web.php:25-321` ببادئة `config('app.endpoint_url', 'admin/hidden/')` ووسيط `['auth', 'verified']`.
- نماذج المنتج والتصنيف موجودة: `ProductFormPage.tsx`, `FormCategory.tsx`, `CategoryDrawerForm.tsx`, `CategoryTreeAsyncPicker.tsx`.
- التعديل الجماعي المتوفر حالياً: **استرجاع/حذف سلة المهملات فقط** (`bulkRestore`, `bulkForceDelete`)؛ **لا يوجد Bulk Edit** للخصائص.
- الصلاحيات: `spatie/laravel-permission` عبر `PermissionMiddleware`. توجد Policy واحدة فقط (`ProductCollectionPolicy.php`).
- **ثغرة أمنية مكتشفة:** في `Modules/Shop/app/Http/Controllers/ProductController.php:38-47` تم تغطية CRUD والوسائط بالصلاحيات، لكن **تم إغفال حماية** `trash`, `restore`, `forceDelete`, `bulkRestore`, `bulkForceDelete`, `restoreAll`, `forceDeleteAll` (على عكس `ProductCategoryController.php:40-49` التي تحميها).

### 1.6 تطبيق Flutter (`rwnaqk_frontend`)
- **الإدارة الفعلية للحالة:** **`flutter_riverpod: ^3.5.0`** (`pubspec.yaml:49`) — `main.dart:108-156` (`ProviderContainer` + `UncontrolledProviderScope`) + `AppRouter` (`lib/routes/app_router.dart`).
- **الكتالوج والـ Cache:**
  - `ProductsRepositoryImpl` (`lib/modules/catalog/data/repositories/products_repository_impl.dart`) + `CatalogCacheStore` (`catalog_cache_store.dart:23-31`: تصنيفات 10 د، علامات 15 د، envelopes 2 د / LRU 40، تفاصيل 5 د / LRU 30).
  - الصفحة الرئيسية: `GET /api/v1/home/bootstrap` مع `ETag` / `304` و`HomeLocalCache` (SWR). وتبويب `justForYou` جاهز في `home_providers.dart:141-152` ويظهر فقط إذا أعاد الخادم قائمة غير فارغة.
  - القائمة: `ProductsListingNotifier` (`catalog_providers.dart:100-591`) باستخدام `CancelToken` و`_requestSeq`، و`loadMore()` عند `maxScrollExtent - 240` (`products_listing_view.dart:73-79`) مع `limit: 10, skipFacets: true`.
- **نقاط ضعف/أخطاء مكتشفة في Flutter:**
  - `searchProducts()` يرسل باراميتر `q` بينما `getProducts()` / `getProductsWithFacets()` يرسلان `search` (`products_repository_impl.dart:68, 185, 328`).
  - `loadMore()` بلا `CancelToken` ويبتلع الأخطاء بصمت (`catch (_)`, `catalog_providers.dart:366-368`).
  - `wishlist.addRecentlyViewed()` دالة فارغة (`wishlist_providers.dart:281`).
  - `GuestTokenStorage.clearGuestToken()` معرّفة (`guest_token_storage.dart:32`) ولا تُستدعى أبداً عند logout.
- **التتبع والخصوصية:**
  - `FirebaseAnalyticsService` موجود (`firebase_analytics_service.dart`) ومربوط بـ Remote Config `analyticsEnabled`.
  - **لا تُستدعى** `logViewItem`, `logAddToCart`, `logRemoveFromCart`, `logBeginCheckout`, `logPurchase`, `setUserId` في أي مكان بـ `lib/`. الفعلي فقط `screen_view` (`app_launch`) وأحداث البحث (`search_providers.dart:337,362,470,692,696`).
  - لا توجد حزمة `visibility_detector`، ولا زر موافقة/تعطيل تحليلات للمستخدم.

---

## 2. المكونات القابلة لإعادة الاستخدام (قبل بناء أي شيء جديد)

| المكون | الموقع | كيفية إعادة الاستخدام |
|---|---|---|
| **Cloudflare Queue + Outbox + Idempotency + HMAC** | `app/Queue/Cloudflare/*`, `QueueConsumerController.php`, `VerifyCloudflareQueueSignature.php` | جاهزة بالكامل؛ نضيف فقط Job classes الجديدة إلى `allowed_jobs` بعد استكمال تفعيل الـ queue. |
| **`OrderWorkflowService` & `CustomerOrderService`** | `Modules/Shop/app/Services/` | النقطة الموثوقة الوحيدة لإصدار أحداث `product_purchased` و`product_purchase_reversed`. |
| **`order_fulfillment_items`** | `Modules/Shop/database/migrations/2026_12_14_000003` + `2026_12_26_000008` | يحتوي بالفعل كميات التسليم والرفض والإرجاع وتاريخ الاسترجاع. |
| **`CatalogCacheService` & `HomeCacheService`** | `Modules/Shop/app/Services/` | نظام Version-keyed cache متوافق مع `database` store؛ جاهز لاستقبال invalidation/TTL. |
| **`DynamicFilterService` & `FilterCriteriaDTO`** | `Modules/Shop/app/Services/`, `DTOs/` | نستفيد من منطق الفلاتر والأهلية والسعر الفعال والمخزون، دون إعادة بنائه. |
| **`EffectivePriceCalculator`** | `Modules/Shop/app/Services/` | مصدر واحد للسعر والخصم عند تصفية وترتيب المنتجات. |
| **`GuestTokenStorage` + `X-Guest-Token`** | `rwnaqk_frontend/lib/modules/wishlist/data/guest_token_storage.dart` | إعادة استخدام معرف الزائر الموجود مع ضبط دورة حياته عند logout. |
| **`justForYou` tab في Home** | `rwnaqk_frontend/lib/modules/home/providers/home_providers.dart:141-152` | جاهز للعرض عند تزويده من الخادم في `home/bootstrap`. |
| **`CatalogCacheStore` + `HomeLocalCache`** | `rwnaqk_frontend/lib/modules/catalog/data/cache/` | توسيعها لاحترام `discovery_session_id` دون كسر التخزين المؤقت الحالي. |
| **`CategoryTreeAsyncPicker` + `ProductFormPage`** | `Modules/Shop/resources/assets/admin/components/` | إضافة حقل `target_audience` ومصدر الوراثة مباشرة في النماذج القائمة. |

---

## 3. الفجوات بين النظام الحالي والخطة المستهدفة

1. **تعارض Flutter Architecture:** الخطة/الطلب يفترض GetX، بينما الكود الفعلي `flutter_riverpod: ^3.5.0`.
2. **غياب `target_audience` والتصنيف الأساسي:** لا يوجد عمود جمهور على `products`/`product_categories`، ولا `is_primary` على `product_category_mappings`.
3. **غياب `published_at` على `products`:** يؤثر مباشرة على دقة `Freshness` (الاعتماد على `created_at` مؤقتاً أو إضافة عمود).
4. **ثغرات صحة بيانات المبيعات:** `total_sale_count` لا يُحدَّث تلقائياً وفيه تعارض Cast (`decimal:2` مقابل `unsignedBigInteger`).
5. **غياب تتبع الأحداث بالكامل:** لا جداول أحداث/انطباعات/مقاييس يومية، ولا استدعاء لـ `logViewItem` في Flutter، ولا `visibility_detector`.
6. **السلة بلا تخزين خادمي:** `carts` بلا `customer_id` ولا CRUD API؛ لذا لا يمكن تسجيل `added_to_cart`/`removed_from_cart` كأحداث خادم موثوقة حالياً إلا عبر قرار معماري واضح (تفعيل مسار سلة/اقتباس أو قبول إشارة client-side معلمة بدرجة ثقة أقل).
7. **عدم اكتمال تشغيل Cloudflare Queue:** عوائق بيئية موثقة (`CLOUDFLARE_QUEUE_ID`, Secret Manager IAM, migration، وجدولة `outbox-flush`).
8. **عدم وجود Hostinger config في المستودع:** الكود مهيأ لـ Cloud Run API-only؛ يجب تأكيد أين يعمل الـ Consumer/Scheduler فعلياً.
9. **غياب `customer_gender` المقيد وغياب `opt-out` للخصوصية:** `customers.gender` حرّ (`varchar(16)`) ولا يوجد toggle لموافقة التحليلات/التخصيص.
10. **عدم وجود Cursor / Discovery Snapshot:** الـ Pagination الحالي يعتمد `page/per_page` الكلاسيكي مع تباين القيمة الافتراضية (10 مقابل 20).

---

## 4. التغييرات اللازمة لكل مرحلة (مكيّفة مع الكود الفعلي)

| المرحلة | التغييرات الأساسية المتوقعة (ملفات/جداول) |
|---|---|
| **Phase 1 — Audience** | Migration لإضافة `target_audience` (nullable) لـ `product_categories` و`products` (+ قرار `is_primary` في `product_category_mappings`). خدمة `ProductAudienceResolver`. تحديث `ProductController`, `ProductCategoryController`, `ProductFormPage.tsx`, `FormCategory.tsx`, وإصلاح ثغرة صلاحيات Trash في `ProductController.php:38-47`. |
| **Phase 2 — Tracking** | Migration لجدولي `product_interaction_events` (UNIQUE `event_id`) وربط `WishlistApiController` (استخراج Service أو Hook) + `OrderWorkflowService`. Endpoint `POST /api/v1/products/events` مع rate limit وbatch validation. في Flutter: خدمة batching خفيفة (دون تعطيل UI) + `ProductDetailsNotifier.loadProduct` لحدث view + `visibility_detector` أو بديل يدوي للانطباع + زر Privacy/Opt-out. |
| **Phase 3 — Queue** | إغلاق عوائق `docs/cloudflare-queue-integration.md`. إضافة Job classes (`AggregateProductEventsJob`, `CalculateProductRankingJob`, `CleanupDiscoveryDataJob`) إلى `config/queue.php` (`allowed_jobs`). جدول أو علامة batch dedup بالاقتران مع `cloudflare_queue_executions`. جدولة واحدة موثقة ومقفولة (`onOneServer`/lock) لـ `outbox-flush` وتجميع الدفعات. |
| **Phase 4 — Global Ranking** | Migration لـ `product_daily_metrics` و`product_ranking_scores` (وإصلاح cast `total_sale_count`). حساب `GlobalScore` بالخلفية وإعدادات أوزان versioned داخل `config/discovery.php`. حسم مصدر `Freshness` (`published_at` أو `created_at`). |
| **Phase 5 — Diversity & Exploration** | خدمات Pure PHP قابلة للاختبار (`DiversityRankingService`, `ExplorationService`) تستند لتصنيفات وعلامات وسعر المنتج مع Seed الجلسة. |
| **Phase 6 — Sessions & Pagination** | Migration لـ `product_discovery_sessions` (تخزين IDs مضغوط/JSON أو جدول مواقع بعد Benchmark). دعم `discovery_session_id`, `next_cursor`, `has_more` بوضع **opt-in** متوافق مع `page/per_page` القديم. |
| **Phase 7 — Personalization** | Migration لـ `customer_interest_profiles`. تطبيع `customers.gender`. احترام `opt-out` في `customers.user_setting`. |
| **Phase 8 — Integration** | دمج في `ProductApiController` + `HomeCacheService` (`just_for_you`). تحديث `ProductsRepositoryImpl` (مع توحيد `q`/`search`) و`ProductsListingNotifier` (مع `CancelToken` ومعالجة أخطاء `loadMore`). لوحة إعدادات ومراقبة مبسطة في Inertia Admin. |
| **Phase 9 — QA & Rollout** | Feature flags (`config/discovery.php` كلها `false` افتراضياً)، اختبارات شاملة، Benchmark على 1k/5k/10k، ثم إطلاق تدريجي. |

---

## 5. التوصيات الفنية المبنية على الكود الفعلي

1. **لا تُعد اختراع الـ Queue أو الـ Cache:** استثمر البنية الممتازة الموجودة (`CloudflareQueueOutboxService`, `QueueIdempotencyService`, `CatalogCacheService`).
2. **أصلح 3 عيوب صغيرة فورية قبل/ضمن Phase 1:**
   - ثغرة صلاحيات Trash في `ProductController.php:38-47`.
   - خطأ Cast لـ `total_sale_count` في `Product.php:95`.
   - عدم وجود `locale` في مفتاح cache الخاص بالمسار غير المفلتر `ProductApiController.php:94` وتوحيد TTL مع `calculateFacetEnvelopeTtl()`.
3. **لا تعتمد `visibility_detector` قبل قياس أثر الأداء:** في قوائم Flutter السريعة، استخدام `ScrollController` + تتبع موضع بطاقات محدد أو حزمة خفيفة مضبوطة بـ debounce يمنع استنزاف البطارية.
4. **استخدم `customers.user_setting` (JSON موجود أصلاً)** لتخزين تفضيل `personalization_opt_out` بدلاً من إضافة عمود جديد.
5. **نظّم ملفات قواعد `.agents/rules` لاحقاً** (بعد موافقتك) لتعكس Riverpod 3 الفعلي بدل GetX القديم، حتى لا تتضارب التوجيهات في المهام القادمة.

---

## 6. القرارات التي تحتاج إلى موافقتك

| # | القرار | الخيارات | الإيجابيات / السلبيات | التوصية |
|---|---|---|---|---|
| 1 | **إدارة الحالة في Flutter** | (أ) Riverpod 3 الفعلي<br>(ب) إرجاع/بناء GetX | (أ) يطابق `pubspec.yaml` الفعلي دون إعادة كتابة.<br>(ب) مستحيل عملياً ويدمّر التطبيق. | **(أ) اعتماد Riverpod 3** وتحديث الخطة. |
| 2 | **حسم تعارض التصنيفات للجمهور (`target_audience`)** | (أ) إضافة `is_primary` في `product_category_mappings`<br>(ب) إبقاء التعارض → `unknown` | (أ) دقة عالية ومفيد أيضاً لـ Diversity.<br>(ب) أبسط (بلا migration للربط) لكن أقل تغطية. | **(أ) إضافة `is_primary` اختياري** مع fallback إلى `unknown` عند التعارض. |
| 3 | **مصدر `Freshness` (تاريخ النشر)** | (أ) إضافة عمود `published_at`<br>(ب) استخدام `created_at` مؤقتاً | (أ) أدق عند تفعيل مسودات لاحقاً.<br>(ب) صفر migration لكن يظلم منتجاً أُنشئ كمسودة ثم نُشر بعد شهر. | **(أ) إضافة `published_at` nullable** مع fallback لـ `created_at`. |
| 4 | **أحداث السلة (`added_to_cart`)** | (أ) تتبع client-side بوزن ثقة أقل (لا يُسمى server-confirmed)<br>(ب) بناء server-side cart CRUD | (أ) سريع ومتوافق مع بنية التطبيق الحالية.<br>(ب) جهد ضخم وتغيير معماري خارج نطاق المحرك. | **(أ) حالياً** مع الاعتماد الرئيسي على `wishlist` و`cart/quote` و`orders` الموثوقة. |
| 5 | **مكان تشغيل Scheduler / Consumer** | (أ) Cloud Run + Cloud Scheduler (HTTP/CLI)<br>(ب) Hostinger Cron + Cloud Run API | يحتاج تأكيدك لأن المستودع يظهر Cloud Run فقط ولا يحوي إعدادات Hostinger. | تأكيد البيئة الفعلية قبل Phase 3. |
| 6 | **عقد Pagination الجديد** | (أ) opt-in (`use_discovery=1` أو endpoint مستقل)<br>(ب) تعديل `GET /api/v1/products` مباشرة | (أ) لا يكسر نسخ التطبيق القديمة.<br>(ب) قد يكسر العملاء القدامى. | **(أ) opt-in متوافق تماماً** مع إبقاء `page/per_page`. |
| 7 | **احتفاظ الأحداث الخام وخصوصية الزائر** | (أ) 30 يوماً + حذف `guest_token` عند logout<br>(ب) 90 يوماً | (أ) أخف على MySQL وأكثر أماناً للخصوصية.<br>(ب) بيانات أغنى لكن حجم تخزين أكبر. | **(أ) 30 يوماً** للأحداث الخام مع حفظ المقاييس اليومية المجمّعة. |

---

## 7. مخاطر الأداء والأمان والتوافق والتكاليف

- **الأداء (MySQL / Cloud Run):**
  - استعلامات `LIKE '%...%'` + `orWhereHas` في `DynamicFilterService.php:131-151` ستبقى عنق زجاجة عند البحث (خارج نطاق المحرك لكن لا يجب تداخلها مع re-ranking).
  - تخزين Snapshot جلسات لكتالوج 5,000 منتج كـ JSON array (معرفات فقط ~25–30KB مضغوط أو نصي) قد يتضخم بسرعة مع زيارات كثيرة إن لم يُضبط TTL (مثلاً 30–60 دقيقة) وتنظيف دوري.
  - `max_batch_size=1` و`max_concurrency=2` في Worker التجريبي (`wrangler.toml`) قد يرفع عدد الاستدعاءات ويزيد latency إذا أُرسلت دفعات صغيرة جداً.
- **الأمان والخصوصية:**
  - **ثغرة صلاحيات Trash** في `ProductController.php:38-47` يجب سدّها قبل تعديل لوحة الإدارة.
  - `customers.gender` غير مقيّد بـ enum ويجب عدم الوثوق بأي قيمة غير مطبعة.
  - عدم مسح `guest_token` عند logout قد يخلط سلوك مستخدمين على نفس الجهاز.
  - `QueueConsumerController` محمي جيداً بـ HMAC + replay cache + allowlist؛ لا يجب تخفيف أي من هذه القيود.
- **التوافق:**
  - `ProductApiController` يخدم نسختين (envelope وlegacy) وبتباين `per_page` (10 مقابل 20) — أي إضافة يجب أن تحفظ كلا العقدين.
  - توحيد `q`/`search` في Flutter يمنع تضارب مفاتيح Cache بين الشاشات.
- **التكاليف:**
  - تجميع الأحداث بدفعات (من Flutter إلى DB ثم job واحدة مجمعة كل 5 دقائق عند وجود عمل) يحافظ على حصة Cloudflare Queues منخفضة جداً مقارنةً بإرسال مهمة لكل حدث.

---

## 8. خطة تنفيذ محدثة متوافقة مع المشروع الحالي

1. **اعتماد قرارات القسم 6** (خصوصاً Riverpod 3، `is_primary`، `published_at`، موقع Scheduler، ومسار أحداث السلة).
2. **Phase 1 — Target Audience + الإصلاحات العاجلة الصغيرة** (ثغرة Trash، cast `total_sale_count`، locale cache key).
3. **Phase 2 — Interaction Tracking & Privacy** (أحداث المفضلة والطلبات الموثوقة + batching Flutter + `opt-out` في `user_setting`).
4. **Phase 3 — تفعيل Cloudflare Queue & Jobs المجمّعة** (بعد إغلاق عوائق `docs/cloudflare-queue-integration.md`).
5. **Phase 4 — Global Ranking** (المقاييس اليومية + الدرجات المحسوبة مسبقاً + أوزان versioned).
6. **Phase 5 — Diversity & Exploration** (Pure PHP + MMR + Seed ثابت).
7. **Phase 6 — Discovery Sessions & Opt-in Cursor Pagination** (Benchmark على 1k/5k/10k + تنظيف TTL).
8. **Phase 7 — Audience-Aware Gradual Personalization** (`customers.gender` المطبّع + ملف اهتمامات + `opt-out`).
9. **Phase 8 — التكامل (API + Flutter Riverpod 3 + Admin Inertia/React)** (شاملاً `just_for_you` في `home/bootstrap`).
10. **Phase 9 — QA, Optimization & Feature-Flagged Rollout** (إطلاق تدريجي مع جميع الـ flags = `false` افتراضياً).

---

**انتهى تقرير Phase 0 — لم يتم تعديل أي ملف مصدري أو قاعدة بيانات أو إعدادات بيئية. بانتظار اعتمادك للقرارات في القسم 6 وتصريحك ببدء Phase 1.**
