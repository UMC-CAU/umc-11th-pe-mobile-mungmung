import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

class TmdbLoggingInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!kDebugMode) {
      handler.next(options);
      return;
    }
    final maskedHeaders = Map<String, dynamic>.from(options.headers);
    for (final key in maskedHeaders.keys.toList()) {
      if (key.toLowerCase() == 'authorization') {
        maskedHeaders[key] = 'Bearer ***';
      }
    }
    debugPrint('[TMDB 요청] ${options.method} ${options.uri.path}');
    debugPrint('[TMDB 요청 Header] $maskedHeaders');
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (!kDebugMode) {
      handler.next(response);
      return;
    }
    debugPrint(
      '[TMDB 응답] ${response.statusCode} ${response.requestOptions.uri.path}',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (!kDebugMode) {
      handler.next(err);
      return;
    }
    debugPrint('[TMDB 오류] ${err.requestOptions.uri.path}');
    debugPrint('[TMDB 오류 Status Code] ${err.response?.statusCode ?? '응답 없음'}');
    debugPrint('[TMDB 오류 유형] ${err.type.name}');
    handler.next(err);
  }
}
