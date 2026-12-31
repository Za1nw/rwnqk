# Phase 2 — Aggregation-First Interaction Tracking Report (v2.0)

- **الحالة:** Done (محلي فقط — جميع Feature Flags = `false`، لا تفعيل في الإنتاج، لم تبدأ Phase 3)
- **تاريخ التنفيذ:** 29 ديسمبر 2026
- **المرجع المعماري:** `RWNAQK_Product_Discovery_Implementation_Plan_v2.md` (V2.0)
- **نقطة الأساس المعتمدة (Phase 1):** `0b84acb feat(shop): implement product target audience system` (لم يُعَد كتابة تاريخ Git)

---

## 1. ملخص ما تم بناؤه

### أ) الملفات الجديدة والمعدّلة في `rwnaqk-backend`
- `config/discovery.php`:
  - جميع الـ Feature Flags تبدأ `false` افتراضياً (`PRODUCT_DISCOVERY_ENABLED`, `PRODUCT_AUDIENCE_ENABLED`, `PRODUCT_EVENTS_ENABLED`, `PRODUCT_EVENT_PROCESSING_ENABLED`, `PRODUCT_INTEREST_COLLECTION_ENABLED`, `PRODUCT_PERSONALIZATION_ENABLED`, `PRODUCT_EXPLORATION_ENABLED`).
  - حدود حماية MySQL القابلة للضبط (`max_batch_bytes=32768`, `max_events_per_batch=50`, `max_pending_batches=10000`, `max_pending_bytes=104857600`, `max_batch_age_seconds=86400`, `rate_limit_per_actor_per_minute=30`, `rate_limit_global_per_minute=600`).
  - سياسات الاحتفاظ والتكرار (`purge_payload_on_apply=true`, `receipt_retention_days=14`, `event_dedup_ttl_hours=24`, `daily_metrics_retention_days=90`, `occurred_at_max_past_seconds=86400`, `occurred_at_max_future_seconds=300`).
- `Modules/Shop/database/migrations/2026_12_29_000002_create_discovery_tracking_tables.php`:
  - `discovery_event_batches` (`UNIQUE(principal_scope, batch_id)`, `idx_deb_status_retry`, `idx_deb_expires_at`).
  - `discovery_event_dedup_keys` (`event_key CHAR(64) PK`, `idx_dedk_expires_at` — TTL قصير 24 ساعة فقط لمنع تكرار `event_id` عبر دفعات مختلفة، وليس أرشيفاً دائماً).
  - `product_daily_metrics` (`PRIMARY KEY(product_id, metric_date)`, `idx_pdm_date`, `idx_pdm_dirty` — صفوف `sparse`).
  - `discovery_backlog_counters` (صف واحد لحماية O(1) بدون `COUNT(*)` / `SUM()`).
  - `discovery_business_markers` (`PRIMARY KEY(source_type, source_id)` — حالة تراكمية وإصدار لكل بند تجاري لمنع مضاعفة الكميات عند تكرار انتقالات متشابهة).
- `Modules/Shop/app/Services/Discovery/DiscoveryPrincipalResolver.php`:
  - نطاق تتبع معتم (`c:<hmac>` / `g:<hmac>`) مفصول بـ domain tag `rwnaqk-discovery-v2`؛ لا يُخزَّن `guest_token` التجاري خاماً.
  - قراءة `personalization_opt_out` من `customers.user_setting`.
- `Modules/Shop/app/Services/Discovery/DiscoveryBacklogGuard.php`:
  - حجز وتحرير ذري (`lockForUpdate()`) على صف `telemetry_pending` الواحد.
- `Modules/Shop/app/Services/Discovery/DiscoveryBatchIngestService.php`:
  - تحقق كامل من الحجم (`32 KiB`) والعدد (`50`) وأنواع الأحداث المسموح بها (رفض أحداث المبيعات/المفضلة القادمة من Flutter بـ `422`) ونافذة `occurred_at` وصحة `product_id` باستعلام واحد `whereIn`.
  - بصمة `payload_hash` canonical مربوطة بـ `principal_scope` (`200 duplicate` لنفس المحتوى، `409 conflict` لنفس `batch_id` بمحتوى مختلف).
  - إرجاع `503 backpressure` عند تجاوز الحدود دون إسقاط أي دفعة مقبولة مسبقاً.
- `Modules/Shop/app/Services/Discovery/DiscoveryBatchAggregatorService.php`:
  - معالجة Transaction واحدة بقفل `SELECT ... FOR UPDATE`.
  - إعادة التسليم بعد Commit تجد `status = 'applied'` وتعيد `already_applied` دون مضاعفة.
  - منع تكرار `event_id` داخل الدفعة وعبر الدفعات عبر `discovery_event_dedup_keys` (`insertOrIgnore`).
  - ترتيب المفاتيح تصاعدياً (`ksort`) قبل الـ upsert (`INSERT ... ON DUPLICATE KEY UPDATE` على MySQL، وبديل متوافق في SQLite للاختبارات).
  - **تفريغ `payload` فوراً بعد Commit** (`payload = null`, `payload_purged_at = now()`).
  - `pruneExpired()` يحذف فقط مفاتيح dedup المنتهية والـ receipts `applied` المنتهية — **لا يحذف أبداً `pending` أو `processing` أو `failed`**.
- `Modules/Shop/app/Services/Discovery/DiscoveryBusinessEventRecorder.php`:
  - تسجيل تراكمي (`delta = max(0, delivered - applied_purchased)`) لبنود `fulfillment_item` لمنع مضاعفة الكميات عند تكرار الانتقالات.
- `Modules/Shop/app/Http/Controllers/Api/ProductEventsApiController.php` + مسار `POST /api/v1/products/events` في `Modules/Shop/routes/api.php`.
- `Modules/Shop/tests/Feature/DiscoveryInteractionTrackingTest.php`.

### ب) الملفات الجديدة في `rwnaqk_frontend` (Flutter / Riverpod 3)
- `lib/modules/catalog/data/discovery_event_batch_queue.dart`:
  - طابور محلي محدود (`200` حدث / `24h`)، `enabled = false` افتراضياً.
  - ثبات `batch_id` ومحتوى الدفعة عبر retries (عدم إعادة تجميع حدث في دفعة جديدة).
  - exponential backoff مع jitter.
  - `clearForIdentityChange()` لمنع اختلاط البيانات عند تسجيل الخروج أو تبديل الحسابات.
  - dedup داخل جلسة العرض.
- `test/modules/catalog/data/discovery_event_batch_queue_test.dart`.

---

## 2. نتائج الاختبارات الفعلية
| الاختبار | النتيجة | التفاصيل |
|---|---|---|
| `php vendor/bin/phpunit Modules/Shop/tests/Feature/DiscoveryInteractionTrackingTest.php` | **PASS ✅** | **6 tests, 39 assertions** (`9.667s`, Memory `78 MB`) |
| `flutter test test/modules/catalog/data/discovery_event_batch_queue_test.dart` | **PASS ✅** | **4/4 All tests passed** |

---

## 3. قياس الأداء الاصطناعي (100,000 تفاعل على شكل 4,000 دفعة × 25 حدثاً)
> **ملاحظة شفافة:** جرى القياس محلياً على SQLite `:memory:` (بيئة اختبار سريعة لقياس النموذج الحسابي وسلامة التجميع والذاكرة). قياس InnoDB الفعلي (`data_length`, `index_length`, أقفال `FOR UPDATE`, التزامن، deadlocks) **واجب في Phase 3 على MySQL حقيقي**.

| المؤشر | القيمة الفعلية المقاسة |
|---|---:|
| إجمالي التفاعلات المدخلة | `100,000` |
| مجموع العدادات المجمعة بعد المعالجة | `100,000` (`exact_match = true`) |
| عدد عمليات `INSERT` للدفعات | `4,000` (مقابل 100,000 صف خام) |
| عدد صفوف `product_daily_metrics` الناتجة (5,000 منتج / يوم) | `5,000` |
| عدد `payload` المتبقية غير الفارغة بعد Apply | **`0`** |
| متوسط حجم الـ `payload` للدفعة | `2,727.7 bytes` (~`10.91 MB` مؤقتة لـ 100k حدث قبل التفريغ) |
| عدد صفوف `discovery_event_dedup_keys` (نافذة 24h) | `100,000` (تُنظف بعد 24 ساعة) |
| زمن الاستقبال (Ingest) | `0.254 s` |
| زمن التجميع + Dedup + Purge | `1.416 s` |
| ذروة الذاكرة (Peak Memory) | `16 MB` |

**ملاحظة هندسية صريحة حول التخزين (وفق بند 7 من التوجيهات):**
- انخفاض `INSERT` اليومية على `discovery_event_batches` إلى `4,000` لا يعني أن الضغط الكلي انخفض 96%، لأن `discovery_event_dedup_keys` يستقبل صفاً خفيفاً لكل `event_id` خلال نافذة 24 ساعة لمنع التكرار عبر الدفعات، إضافةً إلى `100,000` عملية `upsert` مجمعة إذا كانت كل دفعة تلامس 25 منتجاً مختلفاً.
- رغم ذلك، تبقى `product_daily_metrics` محدودة بـ **5,000 صف يومياً كحد أعلى**، ويُفرّغ `payload` فوراً، وتُنظّف مفاتيح `dedup` بعد 24 ساعة بحيث لا يوجد أي نمو غير محدود!

---

## 4. سياسة الاحتفاظ والتحقق المطلوب قبل Phase 3
- `receipt_retention_days` ضُبط افتراضياً على **14 يوماً** (قابل للتعديل) كقيمة متحفظة بدلاً من افتراض أن 7 أيام كافية دائماً؛ يجب مطابقتها مع أقصى نافذة `retry + DLQ + client replay` الفعلية لـ Cloudflare في **Phase 3**.
- لم يتم ربط `OrderWorkflowService` أو `WishlistApiController` فعلياً بعد لعدم بدء تدفق المعالجة الخلفية في الإنتاج (خدمات `DiscoveryBusinessEventRecorder` جاهزة ومختبرة، وستُربط بعد التحقق من Queue في Phase 3).
- **ما لم يُنفذ (التزاماً بالقيود):**
  - لا تكامل Cloudflare Queues خاص بـ Phase 3.
  - لا Migrations على الإنتاج، لا نشر، لا Firestore، لا Redis.

---

## 5. خطة التراجع (Rollback)
1. إبقاء جميع الـ Feature Flags على `false` (الوضع الافتراضي).
2. التراجع عن الترحيل المحلي عند الحاجة:
   ```bash
   php artisan migrate:rollback --path=Modules/Shop/database/migrations/2026_12_29_000002_create_discovery_tracking_tables.php
   ```
3. لا تتأثر أي جداول منتجات أو طلبات أو مفضلة موجودة.

---

**بانتظار مراجعتك واعتمادك لـ Phase 2 قبل البدء في Phase 3 — Background Processing & Cloudflare Queues Verification.**
