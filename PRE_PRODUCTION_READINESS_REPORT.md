# Pre-Production Readiness Report — RWNAQK Product Discovery Engine (v2.0)

- **الحالة:** Ready for Staging / Hostinger Verification (جميع Feature Flags = `false` في الإنتاج، **لم تبدأ Phase 9C**)
- **تاريخ التقرير:** 29 ديسمبر 2026
- **الفرع (`rwnaqk-backend`):** `feature/product-discovery`

---

## 1. هوية خادم MySQL المختبر محلياً
- **الصورة (`Docker`):** `mysql:latest`
  - `Image Id`: `sha256:66aec17cd21a956029b83f083b813073859e8355dc1a00e55df6ba02f0e32345`
  - `Created`: `2026-07-27T22:08:24.079468627Z`
- **`SELECT VERSION(), @@version_comment`:** **`26.7.0` — `MySQL Community Server - GPL`**
- **تنبيه:** لا يُعتمد توافق `mysql:latest` بديلاً عن مطابقة إصدار MySQL/MariaDB الفعلي على **Hostinger** (وهو استعلام قراءة فقط يتطلب تنفيذه من بيئة Hostinger مباشرة).

---

## 2. مصفوفة القبول النهائية (`PASS` / `FAIL` / `NOT EXECUTED`)

| المتطلب | الحالة | الدليل / السبب |
|---|---|---|
| **Flutter: تسجيل `product_viewed`** | **PASS** | مربوط فعلياً في `ProductDetailsNotifier.loadProduct()` مع `dedupSessionKey`. |
| **Flutter: تسجيل `product_engaged_view`** | **PASS** | مؤقت 8 ثوانٍ يُلغى في `ref.onDispose()` داخل `ProductDetailsNotifier`. |
| **Flutter: تسجيل `addedToCart` / `removedFromCart`** | **PASS** | مربوط فعلياً في `CartNotifier.addToCart()` و`removeFromCart()` (`cart_providers.dart`). |
| **Flutter: `DiscoveryEventFlusher` + أولوية الخادم** | **PASS** | يتوقف تلقائياً عند `503 disabled` من Laravel بحيث لا يتجاوزه Remote Config. |
| **Flutter: `flutter analyze` + `flutter test`** | **PASS** | `No issues found! (6.7s)` + `6/6 All tests passed!`. |
| **Flutter: `product_impression` من Viewport + تحويل `ProductsListingScreen` تلقائياً إلى `/discover`** | **NOT EXECUTED** | لم تُضَف حزمة `visibility_detector`؛ يتطلب تفعيل ربط Scroll/Viewport وتبديل القائمة خلف Remote Config flag ضمن Staging. |
| **Targeted Canary Rollout Gate (`ProductDiscoveryGate`)** | **PASS** | يدعم `DISCOVERY_CANARY_CUSTOMER_IDS` و`DISCOVERY_ROLLOUT_PERCENT` (حتمي لكل `principal_scope`) بدلاً من تشغيل الكل أو لا شيء. |
| **قياس `BINARY(32)` مقابل `CHAR(64)` على MySQL InnoDB (100k صف)** | **PASS** | `BINARY(32)` = `17.09 MB` مقابل `CHAR(64)` = `27.17 MB` (**توفير `37.1%`**). |
| **Crash Before Commit (`ROLLBACK`) على MySQL InnoDB** | **PASS** | الحالة بقيت `pending` والعداد = `0`. |
| **Crash After Commit Before ACK (إعادة تسليم)** | **PASS** | أعاد قراءة `applied` وبقي العداد = `1` دون مضاعفة. |
| **Atomic Batch Claiming (منع تكرار النشر)** | **PASS** | الموزّع الثاني وجد `0` صفوف `pending`. |
| **Stale `processing` Recovery** | **PASS** | استعاد الصف المنتهي `next_retry_at` إلى `pending`. |
| **Dedup TTL Cleanup (`LIMIT 50000`)** | **PASS** | حذف `50,000` صفاً وبقي `50,000` صف بدقة. |
| **اختبار حزمة PHPUnit عبر المراحل 1–8** | **PASS** | `51/51` (ضبط اختبار حارس `dirty_for_ranking` + `10/10, 66 assertions` بعد إضافة `ProductDiscoveryGate`). |
| **قياس `p50/p95/p99` لقراءة Snapshot `pack_gz` على MySQL InnoDB** | **PASS** | `p50=2.250ms`, `p95=2.859ms`, `p99=3.870ms`. |
| **فحص Hostinger: إصدار DB الفعلي + `cron` + DLQ Retention + E2E على Cloudflare Worker/Queue الإنتاجية/Staging** | **NOT EXECUTED** | لا تملك هذه الجلسة وصول SSH/API إلى Hostinger أو لوحة Cloudflare — **مطلوب تنفيذها من صاحب المشروع قبل Phase 9C**. |
| **قياس HTTP الكامل (`GET /api/v1/products` مقابل `/discover`) على Staging MySQL** | **NOT EXECUTED** | يُنفَّذ فور توفر Staging متطابقة مع Hostinger. |

---

## 3. مقارنة التخزين الفعلية: `BINARY(32)` مقابل `CHAR(64)` (`100,000` مفتاح SHA-256)
| النوع | `DATA_LENGTH` | `INDEX_LENGTH` | الإجمالي | نسبة التوفير |
|---|---:|---:|---:|---:|
| **`CHAR(64)`** | `16,351,232 B` (`15.59 MB`) | `12,140,544 B` (`11.58 MB`) | **`28,491,776 B` (`27.17 MB`)** | المرجع |
| **`BINARY(32)`** | `10,010,624 B` (`9.55 MB`) | `7,913,472 B` (`7.55 MB`) | **`17,924,096 B` (`17.09 MB`)** | **`37.1%` توفير** |

*(يمكن اعتماد `BINARY(32)` في تحسين تالٍ مع `hash('sha256', ..., true)` على مستوى Staging إذا رُغب — حالياً بقي `CHAR(64)` دون تعديل كاسر في الهجرة القائمة).*

---

## 4. خطة الإطلاق الآمن (Phase 9C) والتراجع
1. **التحقق على Hostinger أولاً (قراءة فقط):**
   - `SELECT VERSION(), @@version_comment;`
   - التأكد من تشغيل `schedule:run` كل دقيقة على Hostinger.
   - مراجعة أقصى `retry` و`DLQ retention` في Cloudflare Queues.
2. **التفعيل المتدرج المستهدف (Canary):**
   - `PRODUCT_EVENTS_ENABLED=true` + `PRODUCT_EVENT_PROCESSING_ENABLED=true` (Shadow Mode).
   - `discovery:recalculate-rankings --full`.
   - `PRODUCT_DISCOVERY_ENABLED=true` مع `DISCOVERY_CANARY_CUSTOMER_IDS=<ids>` ثم `DISCOVERY_ROLLOUT_PERCENT=10 -> 25 -> 50 -> 100`.
3. **التراجع (Rollback):**
   - إيقاف `PRODUCT_DISCOVERY_ENABLED` و`PRODUCT_EVENTS_ENABLED` أولاً مع ترك `PRODUCT_EVENT_PROCESSING_ENABLED` لإنهاء الدفعات المقبولة بأمان.
   - إذا كان الخلل في المعالجة نفسها، أوقف `PRODUCT_EVENT_PROCESSING_ENABLED=false` مع الاحتفاظ بالدفعات للاسترداد.
   - **لا حذف للجداول أو البيانات.**

**لم تبدأ Phase 9C. بانتظار اعتمادك النهائي بعد إغلاق بنود Hostinger / Cloudflare Staging الموضحة أعلاه.**
