# Phase 3 — Background Processing & Cloudflare Queues Report (v2.0)

- **الحالة:** Done locally — Awaiting Approval (يتطلب تحقق MySQL/InnoDB على بيئة اختبارية قبل تفعيل الإنتاج)
- **تاريخ التنفيذ:** 29 ديسمبر 2026
- **الفرع (`rwnaqk-backend`):** `feature/product-discovery`

---

## 1. إعادة استخدام تكامل Cloudflare Queues الحالي
تم إعادة استخدام البنية القائمة بالكامل دون إنشاء Worker أو Queue جديدة ودون تعديل الأسرار أو IAM:
- **`config/queue.php` (`cloudflare_security.allowed_jobs`):** إضافة `AggregateDiscoveryBatchesJob::class` فقط.
- **`cloudflare_queue_outbox` + `cloudflare_queue_executions` + `QueueIdempotencyService` + HMAC `v1_newline`:** تعمل كما هي تلقائياً عند ضبط `QUEUE_CONNECTION=cloudflare`.
- **لا إرسال للـ `payload` أو بيانات العملاء إلى Queue:** الرسالة تحمل مصفوفة `batchRowIds` (integers فقط، بحد أقصى `20` دفعة في الرسالة الواحدة).
- **لا Jobs فارغة:** `DiscoveryBatchDispatchService` يعود فوراً دون دفع أي رسالة عند غياب عمل.
- **لا إعادة تشغيل `queue:work` القديم.**

---

## 2. الملفات الجديدة والمعدّلة (`rwnaqk-backend`)
### ملفات جديدة
- `Modules/Shop/app/Jobs/AggregateDiscoveryBatchesJob.php` (`$timeout = 45s` أقل من مهلة Cloudflare Worker `60s`، `$tries = 3`, `$backoff = [10, 30, 60]`).
- `Modules/Shop/app/Services/Discovery/DiscoveryBatchDispatchService.php` (تجميع حتى 20 معرّف دفعة + استرداد دفعات `processing` العالقة بعد `300s`).
- `Modules/Shop/app/Services/Discovery/DiscoveryMaintenanceService.php` (`reconcileBacklogCounters`, `pruneExpiredData`, `getHealthMetrics`).
- `Modules/Shop/tests/Feature/DiscoveryBackgroundProcessingTest.php`.

### ملفات معدّلة
- `config/discovery.php`: قسم `processing` (`max_batches_per_job=20`, `stale_processing_seconds=300`, `prune_chunk_size=500`, `job_timeout_seconds=45`, `queue_name=default`).
- `config/queue.php`: تسجيل `AggregateDiscoveryBatchesJob::class` ضمن `allowed_jobs`.
- `routes/console.php`:
  - جدولة `discovery:dispatch-batches` (كل 5 دقائق، `withoutOverlapping()`, خلف `PRODUCT_EVENT_PROCESSING_ENABLED`).
  - جدولة `discovery:reconcile-backlog` (كل ساعة، `withoutOverlapping()`، خلف `PRODUCT_EVENT_PROCESSING_ENABLED`).
  - جدولة `discovery:prune-expired` (يومياً، `withoutOverlapping()`، خلف `PRODUCT_EVENT_PROCESSING_ENABLED`).
  - أوامر CLI: `discovery:dispatch-batches`, `discovery:reconcile-backlog`, `discovery:prune --chunk=500`, `discovery:health`.

---

## 3. مراجعة اتساق مدد الاحتفاظ والـ TTL
- `occurred_at_max_past_seconds = 86400` (24 ساعة) متسق تماماً مع `event_dedup_ttl_hours = 24` ومخزن Flutter المحلي (`24h`).
- `receipt_retention_days = 14` (أسبوعان) يغطي بهامش واسع إعدادات `wrangler.toml` التجريبية (`max_retries=3`, `retry_delay=30s`) وإعادات التسليم عبر Outbox (backoff أقصى 30 دقيقة × 5 محاولات). **ملاحظة:** يُعاد التأكيد على أقصى مدة احتفاظ لـ DLQ في لوحة Cloudflare الفعلية قبل التفعيل الإنتاجي.
- `pruneExpiredData()` يحذف فقط مفاتيح dedup المنتهية والـ receipts `applied` المنتهية و`product_daily_metrics` الأقدم من 90 يوماً — **ولا يحذف أبداً** أي دفعة `pending` أو `processing` أو `failed`.

---

## 4. تقدير استهلاك Cloudflare Queues (وفق تسعيرة العمليات: Write + Read + Delete = 3 عمليات لكل رسالة)

الافتراضات: متوسط **25 حدثاً/دفعة**، وتجميع **20 دفعة/رسالة Queue** (= **500 حدث/رسالة**).

| السيناريو اليومي | عدد الدفعات | رسائل Queue يومياً | عمليات أساسية (×3) | مع 10% Retry | التقدير الشهري (×30) |
|---|---:|---:|---:|---:|---:|
| **100,000 تفاعل/يوم** | `4,000` | **`200` رسالة** | `600` عملية | `~660` عملية | **~19,800 عملية/شهر** |
| **1,000,000 تفاعل/يوم** | `40,000` | **`2,000` رسالة** | `6,000` عملية | `~6,600` عملية | **~198,000 عملية/شهر** |

*(للمقارنة: بدون تجميع الدفعات — رسالة لكل حدث — كان استهلاك 1,000,000 تفاعل سيبلغ ~3,000,000 عملية/يوم = 90 مليون عملية/شهر! بينما التجميع المزدوج 25×20 يقلّص العمليات بمقدار **500×** تقريباً).*

---

## 5. نتائج الاختبارات الفعلية وفجوة MySQL المحلية
| الاختبار / الفحص | النتيجة | التفاصيل |
|---|---|---|
| `php vendor/bin/phpunit Modules/Shop/tests/Feature/DiscoveryBackgroundProcessingTest.php Modules/Shop/tests/Feature/DiscoveryInteractionTrackingTest.php` | **PASS ✅** | **11 tests, 60 assertions** (`31.180s`, Memory `80 MB`) |
| فحص توفر MySQL / MariaDB محلياً على جهاز Windows | **غير متوفر محلياً** | لا يوجد `mysql`/`mysqld` أو خدمة MySQL محلية على الجهاز. |

> [!WARNING]
> **فجوة تحقق إلزامية قبل التفعيل الإنتاجي:**  
> لم يُنفَّذ اختبار التزامن على **MySQL/InnoDB حقيقي** لعدم توفر خادم MySQL محلي على هذا الجهاز. يجب قبل تفعيل `PRODUCT_EVENT_PROCESSING_ENABLED` في الإنتاج تشغيل اختبار على قاعدة MySQL اختبارية معزولة يتحقق من:
> 1. `SELECT ... FOR UPDATE` وConcurrent Duplicate Delivery.
> 2. `INSERT ... ON DUPLICATE KEY UPDATE` وسلوك Deadlocks وإعادة المحاولة.
> 3. `data_length` و`index_length` الفعليين لـ `discovery_event_batches` و`discovery_event_dedup_keys` و`product_daily_metrics`.
> 4. سلامة `discovery_backlog_counters` تحت انقطاع Consumer لمدة 1/6/24 ساعة والاسترداد.

---

## 6. المخاطر والتراجع (Rollback)
- **المخاطر:**
  - إذا لم يُشغّل `schedule:run` على Hostinger كل دقيقة فلن تعمل أوامر `dispatch-batches` / `reconcile-backlog` / `prune`؛ يجب التحقق من cron الفعلي على Hostinger.
  - لا تستخدم SQLite كدليل وحيد على أداء locking في MySQL.
- **حماية العمليات التجارية:** جميع مسارات O(1) backlog وJobs معزولة تماماً خلف Flags ولا تؤثر على الطلبات أو المدفوعات أو الإشعارات عند توقفها.
- **التراجع (Rollback):**
  - إبقاء `PRODUCT_EVENTS_ENABLED=false` و`PRODUCT_EVENT_PROCESSING_ENABLED=false`.
  - إزالة `AggregateDiscoveryBatchesJob::class` من `allowed_jobs` إذا لزم، دون المساس بأي جداول تجارية.

---

**لم تبدأ Phase 4 — Global Ranking. بانتظار اعتمادك قبل الانتقال إلى المرحلة الرابعة.**

---

## 7. تحديث التحصين قبل Phase 4 (Hardening Addendum)
- **منع إعادة نشر نفس الدفعات المعلقة (`Atomic Claiming`):** تم تعديل `DiscoveryBatchDispatchService::dispatchNextPendingGroup()` لحجز الدفعات ذرياً داخل Transaction (`lockForUpdate()`) وتحويل حالتها إلى `processing` مع ضبط مهلة `next_retry_at = now + stale_processing_seconds` قبل النشر. في حال فشل النشر يُرجَع الحجز إلى `pending`.
- **استرداد `processing` العالقة:** يعتمد الآن على انتهاء المهلة (`next_retry_at <= now`) وليس `received_at`، حتى لا تُسترد دفعة قديمة ما زالت تُعالج فعلياً.
- **مراجعة TTL مفاتيح منع التكرار:** رُفع `event_dedup_ttl_hours` افتراضياً من `24` إلى **`48` ساعة** ليغطي `occurred_at_max_past (24h) + max_batch_age processing delay (24h)`.
- **بيئة Docker:** تم التحقق من توفر `Docker Engine 29.7.2` محلياً لتشغيل حاوية MySQL/InnoDB اختبارية معزولة قبل التفعيل الإنتاجي.
- **اختبار التحصين:** تمت إضافة `test_dispatcher_atomic_claim_prevents_double_dispatch` في `ProductRankingAndAudienceAwareTest` ونجح بالكامل ✅.
