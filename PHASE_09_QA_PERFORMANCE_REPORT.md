# Phase 9A & 9B — Final Integration, QA & Performance Report (v2.0)

- **الحالة:** Done locally — Awaiting Explicit Approval قبل **Phase 9C — Incremental Rollout**
- **تاريخ التقرير:** 29 ديسمبر 2026
- **بيئة اختبار MySQL المعزولة:** Docker `mysql:latest` (`VERSION() = 26.7.0`, InnoDB) على `127.0.0.1:3307` (تم إيقاف وحذف الحاوية المؤقتة `rwnaqk-discovery-mysql` بعد انتهاء القياس).

---

## 1. ملخص Phase 9A — Final Integration
- **`WishlistApiController.php`:** ربط آمن (خلف `PRODUCT_EVENTS_ENABLED=false` وضمن `try/catch`) لتسجيل `product_favorited` / `product_unfavorited` عبر `DiscoveryBusinessEventRecorder::recordFavoriteTransition()`.
- **`rwnaqk_frontend/lib/modules/catalog/data/discovery_event_flusher.dart`:**
  - `DiscoveryEventFlusher` لإرسال الدفعات عند بلوغ الحد (`25` حدثاً) أو دورياً (`45s`) مع احترام الخلفية/المقدمة.
  - **أولوية الخادم:** إذا أعاد Laravel HTTP `503 disabled` يتوقف الـ flusher تلقائياً ولا يستطيع Remote Config تجاوز تعطيل الخادم.
- **`rwnaqk_frontend/lib/modules/catalog/providers/discovery_providers.dart`:** إضافة `discoveryEventFlusherProvider` بجانب `discoveryEventQueueProvider`, `discoveryPrivacyProvider`, `discoverySessionProvider`.
- **لا إضافة لـ `visibility_detector` أو أي حزم خارجية جديدة.**

---

## 2. نتائج Phase 9B — قياسات MySQL/InnoDB الفعلية (`100,000` تفاعل + `5,000` منتج)

### أ) سلامة المعالجة والتكرار
| المؤشر | النتيجة الفعلية على MySQL InnoDB |
|---|---:|
| إجمالي التفاعلات المدخلة (`4,000` دفعة × `25`) | `100,000` |
| مجموع العدادات في `product_daily_metrics` | **`100,000`** (`exact_match = true`) |
| عدد `payload` المتبقية غير الفارغة بعد `apply` | **`0`** |
| عدد صفوف `product_daily_metrics` (يوم واحد / 5k منتج) | `5,000` |
| عدد صفوف `product_ranking_scores` | `5,000` |

### ب) زمن قراءة الصفحة التالية (`Session Read + pack_gz Decode` — 5,000 منتج)
| المقياس | القياس الفعلي | الهدف المعتمد | الحالة |
|---|---:|---:|---|
| **`p50`** | **`2.250 ms`** | `< 300 ms` | ✅ متفوق |
| **`p95`** | **`2.859 ms`** | `< 300 ms` | ✅ متفوق بـ 100× |
| **`p99`** | **`3.870 ms`** | `< 300 ms` | ✅ متفوق |

*(وزمن Two-Stage Ranking عند إنشاء جلسة جديدة لـ 5,000 منتج `head_size=200` ≈ **`157 ms`**، أقل بكثير من هدف `800 ms`!)*

### ج) أحجام الجداول والفهارس الفعلية (`information_schema.TABLES` بعد `ANALYZE TABLE`)
| الجدول | عدد الصفوف (تقدير InnoDB) | `DATA_LENGTH` | `INDEX_LENGTH` | الإجمالي |
|---|---:|---:|---:|---:|
| `product_daily_metrics` | `5,000` | `416 KB` | `224 KB` | **`640 KB`** |
| `product_ranking_scores` | `4,980` | `336 KB` | `112 KB` | **`448 KB`** |
| `product_discovery_sessions` (100 جلسة × 5k منتج) | `98` | `2.52 MB` | `48 KB` | **`2.56 MB`** |
| `discovery_event_batches` (4,000 بعد `payload = NULL`) | `3,998` | `13.05 MB`* | `720 KB` | **`13.75 MB`** |
| `discovery_event_dedup_keys` (100,000 صف / TTL) | `102,546` | **`14.58 MB`** | **`12.58 MB`** | **`27.16 MB`** |

*\*ملاحظة InnoDB مهمة:* عند تفريغ `MEDIUMTEXT` إلى `NULL` يحتفظ InnoDB بالصفحات المحجوزة لإعادة الاستخدام الداخلي (دون استرجاع تلقائي لنظام الملفات إلا مع `OPTIMIZE TABLE`).

---

## 3. اختبارات الانحدار وFlutter
| الفحص / الحزمة | النتيجة | التفاصيل |
|---|---|---|
| حزمة PHPUnit الكاملة (`9` ملفات عبر Phases 1–8) | **PASS ✅** | **`51 / 51 tests` (`243 assertions`)** — بعد ضبط `updated_at` في `test_recalculate_dirty_updates_scores_and_rejects_stale_overwrite` ليعبر هامش `< snapshotAt - 1s` (`4/4, 23 assertions` ✅). |
| `flutter analyze` (`discovery_event_flusher.dart`, `discovery_providers.dart`) | **PASS ✅** | **`No issues found! (7.7s)`** |
| `flutter analyze` (6 ملفات سابقة في Phase 8) | **PASS ✅** | **`No issues found! (19.4s)`** |
| `flutter test` (`discovery_session_state_test.dart`, `discovery_event_batch_queue_test.dart`) | **PASS ✅** | **`6/6 All tests passed!`** |
| `npm run build` (`rwnaqk-backend` مع `discovery-status.tsx`) | **PASS ✅** | **`exit code 0`, `5517 modules transformed`** |

---

## 4. الملاحظات التحسينية والموانع قبل Phase 9C (الإطلاق التدريجي)
### تحسينات مكتشفة من قياس MySQL الفعلي
1. **تحويل `event_key` في `discovery_event_dedup_keys` مستقبلاً من `CHAR(64)` إلى `BINARY(32)`** يقلّص حجم الجدول + الفهرس بنحو **~40%** (من `27.16 MB` إلى ~`16 MB` لكل 100k حدث).
2. **استخدام Multi-row `INSERT IGNORE` + Multi-row `ON DUPLICATE KEY UPDATE`** في `DiscoveryBatchAggregatorService` (قلّص زمن معالجة 100k حدث على TCP MySQL بشكل جذري مقارنة بالاستعلام الفردي لكل حدث).

### موانع إلزامية قبل تفعيل أي Flag في الإنتاج (Phase 9C)
1. التحقق من **إصدار MySQL/MariaDB الفعلي على Hostinger** (الحاوية المحلية استخدمت `mysql:latest` بإصدار `26.7.0`).
2. التحقق من تشغيل **cron `schedule:run` كل دقيقة على Hostinger** ونافذة **DLQ retention** الفعلية في Cloudflare Queues.
3. تنفيذ Migration محلياً ثم Staging والتحقق من E2E عبر **Cloudflare Queue/Worker الحقيقيين** (وليس محلياً فقط).
4. ربط عرض البطاقات (`product_impression`) والمشاهدة المطولة (`engaged_view`) داخل واجهات `ProductsListingScreen` / `ProductDetailsScreen` عند اعتماد التفعيل التدريجي.

---

## 5. خطة التفعيل التدريجي (Phase 9C) وخطة التراجع
1. **تفعيل `PRODUCT_EVENTS_ENABLED=true` + `PRODUCT_EVENT_PROCESSING_ENABLED=true`** (مع `PRODUCT_DISCOVERY_ENABLED=false`) → جمع ومراقبة `discovery_backlog_counters` لعدة أيام (Shadow Mode).
2. **تشغيل `discovery:recalculate-rankings --full`** وحساب `product_ranking_scores` لجميع المنتجات النشطة.
3. **تفعيل `PRODUCT_DISCOVERY_ENABLED=true`** لمجموعة محدودة ومراقبة `p50/p95` ومعدل التحويل والـ coverage من صفحة `/admin/.../products/discovery`.
4. **تفعيل `PRODUCT_INTEREST_COLLECTION_ENABLED=true`** أخيراً بعد استقرار المرحلة السابقة.
5. **Rollback الفوري:** إطفاء Feature Flags فقط دون حذف أي جداول أو بيانات.

**لم تبدأ Phase 9C. جميع Feature Flags ما تزال `false`. بانتظار اعتمادك الصريح.**
