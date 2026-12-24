import 'dart:async';

import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:rwnaqk_frontend/core/services/cache/app_image_storage_service.dart';
import 'package:rwnaqk_frontend/core/services/cache/image_cache_config.dart';

/// مهلة صارمة لاستجابة الخادم ولكل دفعة بيانات أثناء تنزيل الصورة لمنع تعليق المؤشر للأبد.
const Duration _kImageRequestTimeout = Duration(seconds: 10);
const Duration _kImageChunkTimeout = Duration(seconds: 10);

class _TimeoutFileServiceResponse implements FileServiceResponse {
  _TimeoutFileServiceResponse(this._delegate);

  final FileServiceResponse _delegate;

  @override
  Stream<List<int>> get content => _delegate.content.timeout(
        _kImageChunkTimeout,
        onTimeout: (sink) {
          sink.addError(
            TimeoutException('Image stream stalled', _kImageChunkTimeout),
          );
          sink.close();
        },
      );

  @override
  int? get contentLength => _delegate.contentLength;

  @override
  int get statusCode => _delegate.statusCode;

  @override
  DateTime get validTill => _delegate.validTill;

  @override
  String? get eTag => _delegate.eTag;

  @override
  String get fileExtension => _delegate.fileExtension;
}

class _TimeoutHttpFileService extends FileService {
  _TimeoutHttpFileService() : _delegate = HttpFileService() {
    concurrentFetches = 6;
  }

  final HttpFileService _delegate;

  @override
  Future<FileServiceResponse> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    final response = await _delegate
        .get(url, headers: headers)
        .timeout(_kImageRequestTimeout);
    return _TimeoutFileServiceResponse(response);
  }
}

/// مدير كاش الصور الموحد للتطبيق مع تحكم مركزي وحماية التخزين [AppImageCacheManager]
class AppImageCacheManager extends CacheManager with ImageCacheManager {
  static final AppImageCacheManager instance = AppImageCacheManager._();

  AppImageCacheManager._()
      : super(
          Config(
            ImageCacheConfig.cacheKey,
            stalePeriod: ImageCacheConfig.stalePeriod,
            maxNrOfCacheObjects: ImageCacheConfig.maxNrOfCacheObjects,
            fileService: _TimeoutHttpFileService(),
          ),
        );

  /// مسح الكاش بالكامل بالتزامن مع خدمة التخزين المحدودة
  @override
  Future<void> emptyCache() async {
    await super.emptyCache();
    await AppImageStorageService.instance.clearAllCache();
  }
}
