import 'package:dio/dio.dart';
import 'package:movielog/core/network/api_error.dart';
import 'package:movielog/data/models/favorite_response_dto.dart';

class FavoriteApiService {
  FavoriteApiService(this._dio);

  final Dio _dio;
  static const _path = '/favorites';

  Future<FavoriteResponseDto> addFavorite(int movieId) async {
    final response = await _dio.post(_path, data: {'movieId': movieId});
    final favorite = parseResult(response, FavoriteResponseDto.fromJson);
    if (favorite.movieId != movieId) {
      throw const FormatException('즐겨찾기 응답의 영화 ID가 일치하지 않습니다.');
    }
    return favorite;
  }

  Future<List<FavoriteResponseDto>> fetchMyFavorites() async {
    final response = await _dio.get(_path);
    return parseResult(
      response,
      (value) => (value as List).map(FavoriteResponseDto.fromJson).toList(),
    );
  }

  Future<bool> checkFavorite(int movieId) async {
    final response = await _dio.get('$_path/$movieId');
    return parseResult(
      response,
      (value) => (value as Map)['isFavorite'] as bool,
    );
  }

  Future<void> deleteFavorite(int movieId) async {
    final response = await _dio.delete('$_path/$movieId');
    if (response.statusCode != 200) {
      throw DioException.badResponse(
        statusCode: response.statusCode ?? 0,
        requestOptions: response.requestOptions,
        response: response,
      );
    }
    // Delete endpoints return a successful common response with `result: null`.
    parseResponse<Object?>(response, (value) => value);
  }
}
