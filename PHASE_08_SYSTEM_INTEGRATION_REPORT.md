# Phase 8 — Laravel API, Flutter & Admin Integration Report (Completion)

- **الحالة:** Done locally — Awaiting Approval (جميع Feature Flags = `false`، لا تفعيل إنتاج، لم تبدأ Phase 9)
- **تاريخ التحديث:** 29 ديسمبر 2026
- **الفرع (`rwnaqk-backend`):** `feature/product-discovery`

---

## 1. الشاشات والمكونات التي تم ربطها فعلياً

### أ) لوحة الإدارة (`rwnaqk-backend` — React / Inertia)
- **الصفحة الجديدة:** `Modules/Shop/resources/assets/admin/pages/discovery-status.tsx` (مسار `GET /admin/.../products/discovery` باسم `product.products.discovery.index` ومحمية بصلاحية `view_product`).
- **المصدر:** `DiscoveryAdminStatusController::status()` يعيد Inertia Page عند طلب المتصفح وJSON عند `expectsJson()`.
- **البيانات المعروضة (فعلية فقط، للقراءة والمراقبة):**
  - حالة جميع Feature Flags.
  - عدد المنتجات المحسوبة / إجمالي النشطة + نسبة التغطية + آخر `calculated_at`.
  - إصدار الخوارزمية وأوزانها.
  - حالة `discovery_backlog_counters` (`pending`, `processing`, `failed`, `bytes`, `oldest_pending_age_seconds`, `dedup_keys_count`).
  - عدد الجلسات النشطة وإجمالي حجم Snapshots (`bytes`).
  - **تمييز واضح بين:** `distinct_customers` (عدد العملاء) و`interest_profile_rows` (عدد صفوف الأبعاد).

### ب) Laravel API
- `GET /api/v1/products/discover` (Opt-in خلف `PRODUCT_DISCOVERY_ENABLED` — يرجع `503 disabled` افتراضياً).
- `GET /api/v1/customer/privacy/personalization` (قراءة الحالة الموثوقة من الخادم — `DiscoveryPrivacyApiController@show`).
- `PUT /api/v1/customer/privacy/personalization` (تحديث `personalization_opt_out` + حذف الاهتمامات وإلغاء الجلسات فوراً عند التفعيل).
- إبقاء `GET /api/v1/products` والبحث والترتيب الصريح دون أي تعديل.

### ج) Flutter (`rwnaqk_frontend` — Riverpod 3)
- `lib/modules/catalog/data/catalog_endpoints.dart`: إضافة `productsDiscover`, `productEvents`, `customerPrivacyPersonalization`.
- `lib/modules/catalog/providers/discovery_providers.dart`:
  - `discoveryEventQueueProvider` (مربوط تلقائياً بـ `authSessionProvider.customerId` لتفريغ الدفعات عند logout أو تبديل الحساب؛ `enabled = false` افتراضياً).
  - `discoveryPrivacyProvider` (`loadStatus()` و`setOptOut(bool)` مع تفريغ فوري للطابور وإعادة تعيين الجلسة عند التفعيل).
  - `discoverySessionProvider` (يحمل `DiscoverySessionState` ويعيد التعيين تلقائياً عند تغير الهوية).
- `lib/modules/catalog/providers/catalog_providers.dart`:
  - ربط `ProductDetailsNotifier.loadProduct()` بتسجيل `product_viewed` عبر `discoveryEventQueueProvider` مع `dedupSessionKey` لمنع التكرار عند rebuild.
- `lib/modules/customer/views/settings_view.dart`:
  - إضافة خيار `SwitchListTile.adaptive` **«تخصيص الاكتشاف والترتيب»** داخل مجموعة `السياسات والخصوصية` للعميل المصادق فقط.

---

## 2. نتائج التحقق والاختبارات الفعلية
| الفحص / الاختبار | النتيجة | التفاصيل |
|---|---|---|
| `flutter analyze` (6 ملفات معدّلة/جديدة) | **PASS ✅** | **`No issues found! (19.4s)`** |
| `flutter test test/modules/catalog/data/discovery_session_state_test.dart test/modules/catalog/data/discovery_event_batch_queue_test.dart` | **PASS ✅** | **`6/6 All tests passed!`** |
| `php vendor/bin/phpunit Modules/Shop/tests/Feature/ProductDiscoveryIntegrationTest.php` | **PASS ✅** | **`OK (5 tests, 45 assertions)` (`10.523s`)** |
| `npm run build` (`rwnaqk-backend` مع `discovery-status.tsx`) | **PASS ✅** | **`exit code 0`, `5517 modules transformed` (`2m 5s`)** |

---

## 3. ما بقي اختيارياً/مؤجلاً إلى بوابة الإطلاق (Phase 9)
بكل شفافية ودون ادعاء اكتمال غير متحقق:
- **تتبع ظهور البطاقات (`product_impression`) من Viewport والمشاهدة المطولة (`engaged_view`) والمؤقت الدوري لإرسال الدفعات (`flush`):** مؤجلة لتفعيلها معاً خلف Flag بعد اجتياز اختبارات MySQL/InnoDB على بيئة Staging في **Phase 9** (لتفادي أي حمل أو استخدام حزمة `visibility_detector` قبل الحاجة الفعلية).
- **تحويل `ProductsListingScreen` تلقائياً إلى `GET /api/v1/products/discover`:** البنية والـ Providers (`discoverySessionProvider`) والـ endpoints جاهزة؛ وسيُفعّل التبديل خلف Remote Config flag في **Phase 9** مع fallback آمن دون خلط صفحات Cursor مع `page/per_page`.
- **اختبار MySQL/InnoDB على حاوية Docker مخصصة وقياس `p50/p95` الفعلي:** بوابة أساسية في **Phase 9** قبل رفع أي flag في الإنتاج.

---

## 4. سياسة التراجع (Rollback)
- **التراجع الأساسي:** إبقاء/إعادة جميع Feature Flags إلى `false` في الخادم والتطبيق دون حذف أي بيانات أو تنفيذ `migrate:rollback`.

**لم تبدأ Phase 9. بانتظار اعتمادك قبل الانتقال إلى Phase 9 — QA, Optimization & Incremental Rollout.**
