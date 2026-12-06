import 'package:dio/dio.dart';

Dio createMovieLogClient() {
  return Dio(
    BaseOptions(
      baseUrl: 'http://52.62.28.159',
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  );
}
