# توثيق بروتوكولات الشبكة في تطبيق رَوْنَقُك (`HTTP/1.1` / `HTTP/2` / `HTTP/3`)

يوثّق هذا الملف الفروقات العملية بين **HTTP/1.1** و**HTTP/2** و**HTTP/3 (with QUIC)**، وأين وكيف تُستخدم كل تقنية داخل تطبيق **رَوْنَقُك** (`rwnaqk_frontend`)، ولماذا تم اعتماد استراتيجية **التدرّج والتراجع التلقائي (Fallback)** مع التحكم عن بُعد عبر **Firebase Remote Config**.

---

## 1. نظرة عامة على البروتوكولات الثلاثة

### `HTTP/1.1`
- **ما هو:** النسخة الكلاسيكية من بروتوكول HTTP المبنية فوق **TCP** (مع TLS عبر HTTPS)، وبصيغة نصية.
- **كيف يعمل:** طلب واحد نشط لكل اتصال TCP في نفس اللحظة (ولذلك تفتح التطبيقات عدة اتصالات متوازية لتحميل عدة موارد).
- **أبرز المزايا:** مدعوم في كل مكان تقريبًا (جميع الشبكات، الوكلاء، الخوادم، `dart:io`، و`Dio`)، ومثالي للتوافقية المطلقة ورفع الملفات الكبيرة (`FormData`/`Multipart`).
- **أبرز العيوب:** كثرة مصافحات **TCP + TLS**، وبطء واضح عند تحميل عشرات الصور أو طلبات الـ API المتزامنة على شبكات ذات زمن وصول مرتفع (High Latency).

### `HTTP/2`
- **ما هو:** تطوير لـ HTTP مبني فوق **TCP + TLS 1.3** بصيغة ثنائية (Binary).
- **كيف يعمل:** يدعم **تعدد الطلبات (Multiplexing)**، أي إرسال واستقبال عدة طلبات/صور متزامنة داخل **اتصال TCP/TLS واحد** مع ضغط الترويسات (HPACK).
- **أبرز المزايا:** يقلل زمن `TLS`/`TTFB` بشكل ملحوظ لأن مصافحة الاتصال تتم مرة واحدة وتُعاد استخدامها.
- **أبرز العيوب:** **Head-of-Line Blocking على مستوى TCP** — إذا فُقدت حزمة واحدة (Packet Loss) يتوقف تسليم جميع الطلبات المتشاركة في نفس الاتصال حتى تُعاد إرسال الحزمة المفقودة.

### `HTTP/3 (with QUIC)`
- **ما هو:** الجيل الأحدث من HTTP، مبني فوق **UDP** عبر بروتوكول **QUIC** (بدل TCP).
- **كيف يعمل:** يدمج مصافحة النقل والتشفير (TLS 1.3) في مصافحة واحدة أسرع، ويفصل كل طلب في **Stream مستقل**.
- **أبرز المزايا:**
  - **لا يوجد Head-of-Line Blocking بين الطلبات:** إذا ضاعت حزمة تخص صورة واحدة، تكمل باقي الصور وطلبات الـ API فورًا دون انتظار.
  - **أفضل أداءً على شبكات الجوال المتذبذبة** ويدعم الانتقال بين Wi-Fi و4G/5G بسلاسة (Connection Migration).
  - **يدعم 0-RTT** للاتصالات السابقة (آمن للطلبات المقروءة مثل `GET`).
- **أبرز العيوب:** بعض الشبكات أو جدران الحماية تقيّد/تحجب **UDP** على المنفذ `443`، ولا يدعمه `dart:io` افتراضيًا بل يحتاج المحرّكات الأصلية للنظام (`Cronet` على Android و`NSURLSession` على iOS/macOS).

---

## 2. جدول مقارنة سريع

| وجه المقارنة | `HTTP/1.1` | `HTTP/2` | `HTTP/3 (QUIC)` |
|---|---|---|---|
| **بروتوكول النقل** | TCP | TCP | UDP (QUIC) |
| **تعدد الطلبات في اتصال واحد** | لا | نعم | نعم |
| **أثر فقدان الحزم (Packet Loss)** | يؤثر على الاتصال المعني | يبطئ جميع الطلبات في نفس الاتصال | يؤثر على الطلب المتضرر فقط |
| **مصافحة الاتصال** | TCP + TLS (متكررة) | TCP + TLS 1.3 (مرة واحدة) | مدمجة وأسرع (مع 0-RTT) |
| **الاستقرار والتوافقية** | 100% (المرجع الاحتياطي) | عالٍ جدًا | عالٍ مع حاجة لـ Fallback عند حجب UDP |
| **المحرك في Flutter** | `dart:io` / `IOHttpClientAdapter` | حزمة `http2` | `cronet_http` (Android) / `cupertino_http` (iOS/macOS) |

---

## 3. كيف وأين استخدمناها داخل التطبيق؟

```mermaid
flowchart TD
    subgraph IMG["تحميل الصور (AppImageCacheManager)"]
        I0["AppNetworkImage"] --> I1{"network_http3_enabled؟"}
        I1 -->|نعم - Android/iOS| I2["HTTP/3 الأصلي (Cronet / NSURLSession)"]
        I1 -->|لا أو غير متوفر| I3["HTTP/2 المشترك (_PooledHttp2Origin)"]
        I2 -->|فشل قبل الترويسات| I4["HTTP/1.1 (HttpFileService)"]
        I3 -->|فشل| I4
        I4 -->|ضمن سقف 20s| I5["Retry مرة واحدة ثم Placeholder"]
    end

    subgraph API["طلبات الـ API (ApiClient / Dio)"]
        A0["طلب API"] --> A1{"GET / HEAD فقط؟ و network_http3_enabled؟"}
        A1 -->|نعم| A2["ApiHttp3Client (Cronet / NSURLSession)"]
        A1 -->|لا: POST/PUT/DELETE/FormData| A3["StartupHttp2 (Android - HTTP/2)"]
        A2 -->|غير مؤهل أو فشل قبل الترويسات| A3
        A3 -->|غير مؤهل أو فشل| A4["IOHttpClientAdapter (HTTP/1.1)"]
    end
```

### أولًا: تحميل الصور (`media.rwnqk.com`)
- **الملف الرئيسي:** [`lib/core/services/cache/app_image_cache_manager.dart`](../../lib/core/services/cache/app_image_cache_manager.dart)
- **المكون العارض:** [`lib/core/widgets/app_network_image.dart`](../../lib/core/widgets/app_network_image.dart)
- **الحزم المستخدمة:** `cronet_http` (Android)، `cupertino_http` (iOS/macOS)، `http2`، `flutter_cache_manager`.
- **الآلية:**
  1. **الأولوية الأولى (`HTTP/3`):** عبر `CronetEngine` (`enableQuic: true`, `enableHttp2: true`, `enableBrotli: true`) على Android و`URLSessionConfiguration.ephemeralSessionConfiguration()` على iOS/macOS. تم تعطيل كاش القرص الداخلي فيهما حتى تبقى الميزانية محكومة حصريًا بـ `AppImageStorageService` (`100 MB`).
  2. **الأولوية الثانية (`HTTP/2`):** اتصال مشترك لكل نطاق HTTPS عبر `_PooledHttp2Origin` عند عدم توفر المحرّك الأصلي أو تعطيل `HTTP/3`.
  3. **الأولوية الثالثة (`HTTP/1.1`):** عبر `HttpFileService` مع إعادة محاولة (`_kMaxImageAttempts = 2`).
- **السقف الزمني الصارم:** `_kOverallImageTimeout = 20s` (بحد أقصى `10s` لكل مرحلة/دفعة) لمنع تكدّس المهلات وتعليق بطاقات المنتجات على مؤشر التحميل.
- **التقارير في Debug:** يُطبع تقرير كامل عند فشل أي مرحلة أو تخطي أي رابط (`[ImageLoadError]` و`[AppNetworkImage] FAILED`) في وضع `kDebugMode` فقط.

### ثانيًا: طلبات الـ API (`app.rwnqk.com`)
- **الملفات الرئيسية:**
  - [`lib/core/network/api_client.dart`](../../lib/core/network/api_client.dart) (`_ApiIoAdapter`)
  - [`lib/core/network/api_http3_client.dart`](../../lib/core/network/api_http3_client.dart) (`ApiHttp3Client`)
  - [`lib/core/network/startup_http2.dart`](../../lib/core/network/startup_http2.dart) (`StartupHttp2`)
- **الآلية:**
  1. **`HTTP/3` (`h3-native`):** يُستخدم **حصريًا لطلبات القراءة الآمنة (`GET` و`HEAD`) عبر `HTTPS` بدون `body`** (`options.data == null`)، مع تعطيل كاش القرص الداخلي لحماية التوكنات واستجابات الحسابات.
  2. **`HTTP/2` (`StartupHttp2`):** يُستخدم لتسريع طلبات الـ API على `Android` (بما فيها القراءات والكتابات المحدودة بصيغة JSON على `app.rwnqk.com`).
  3. **`HTTP/1.1` (`IOHttpClientAdapter`):** يُستخدم لرفع الملفات (`FormData` / `Stream` مثل إيصالات الدفع) وكطبقة تراجع مضمونة دائمًا لأي طلب يتعثر عبر `HTTP/3` أو `HTTP/2`.

---

## 4. لماذا اخترنا هذه الهندسة؟

1. **الواقع الفعلي للشبكة (`YE` → Cloudflare `MCT`):**
   - أظهرت القياسات أن زمن تحميل الصورة نفسها صغير (`~80–250ms`)، بينما التأخير الحقيقي يحدث في **`TLS` و`TTFB`** بسبب **Packet Loss / Jitter** على المسار الدولي (قد يقفز `TTFB` من `235ms` إلى أكثر من `2s` أو يتجاوز `15s`).
   - لذلك فإن **`HTTP/3` (QUIC)** و**`HTTP/2`** يقللان أثر المصافحات وتعدد الطلبات بشكل ملموس، بينما يضمن **`HTTP/1.1`** عدم توقف التطبيق إذا حجبت شركة اتصالات منفذ `UDP`.
2. **الأمان في عمليات الدفع والطلبات:**
   - قصر `HTTP/3` في الـ API على `GET`/`HEAD` يمنع أي مخاطر تتعلق بـ Replay أو إعادة إرسال طلبات إنشاء الطلب/الدفع (`POST`/`PUT`/`DELETE`)، وتبقى حماية `X-Idempotency-Key` كما هي.
3. **إدارة الكاش بدقة:**
   - تعطيل الكاش الداخلي لـ `Cronet` و`NSURLSession` يمنع تكرار استهلاك مساحة التخزين ويحافظ على سياسة `100 MB` للصور وعلى خصوصية بيانات الـ API.

---

## 5. التحكم عن بُعد عبر Firebase Remote Config

تم ربط مفاتيح التحكم في كل من التطبيق ([`lib/core/services/firebase/models/app_remote_config.dart`](../../lib/core/services/firebase/models/app_remote_config.dart)) وقالب Firebase ([`remote_config.json`](../../remote_config.json)) ولوحة تحكم الباك اند (`rwnaqk-backend/Modules/Settings/app/Services/FirebaseRemoteConfigService.php`):

| المفتاح | النوع | الافتراضي | التأثير |
|---|---|---|---|
| `network_http3_enabled` | `BOOLEAN` | `true` | يفعّل/يعطّل `HTTP/3 (QUIC)` **فوراً** لكل من الصور وقراءات الـ API (`GET`/`HEAD`) ويعيدها إلى `HTTP/2`/`HTTP/1.1` بدون تحديث التطبيق. |
| `network_custom_http2_enabled` | `BOOLEAN` | `true` | يتحكم في `HTTP/2` المخصص (`StartupHttp2`) لطلبات الـ API على Android (يطبق عند الإقلاع التالي). |

---

## 6. ملاحظات تشغيل وتشخيص سريعة

- **بعد إضافة `cronet_http` و`cupertino_http`:** يجب عمل **إعادة بناء كاملة (`rebuild`)** للتطبيق على Android/iOS (لا يكفي Hot Reload / Hot Restart).
- **في Cloudflare:** يجب إبقاء **HTTP/2** و**HTTP/3 (with QUIC)** مفعّلين، والتأكد من أن صور `media.rwnqk.com` تُرجع `cf-cache-status: HIT` عند طلبات `GET`.
- **لمعرفة البروتوكول المستخدم في الـ API:** يسجّل `_ApiIoAdapter` القيمة داخل `options.extra['_protocol']` (`h3-native` أو `h2` أو `http/1.1`).
