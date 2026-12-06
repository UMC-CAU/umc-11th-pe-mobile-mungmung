import 'package:dio/dio.dart';
import 'package:movielog/core/network/api_error.dart';
import 'package:movielog/data/models/movie_record.dart';

class MovieRecordApiService {
  MovieRecordApiService(this._dio);
  final Dio _dio;

  Future<MovieRecord> create(CreateMovieRecordRequest request) async {
    final response = await _dio.post(
      '/movie-records',
      data: request.toJson(),
    );
    return parseResult(response, MovieRecord.fromJson);
  }
}
