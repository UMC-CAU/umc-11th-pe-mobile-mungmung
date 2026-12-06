import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:movielog/core/network/api_error.dart';
import 'package:movielog/core/session/session_guard.dart';
import 'package:movielog/core/utils/safe_notify.dart';
import 'package:movielog/data/models/movie_record.dart';
import 'package:movielog/data/models/rating_dto.dart';
import 'package:movielog/data/models/rating_request.dart';
import 'package:movielog/data/services/favorite_api_service.dart';
import 'package:movielog/data/services/movie_record_api_service.dart';
import 'package:movielog/data/services/rating_api_service.dart';

class FavoriteDetailViewModel extends ChangeNotifier with SafeNotify {
  FavoriteDetailViewModel(
    this._favorites,
    this._records,
    this._ratings,
    this._guard,
    this._email,
    this.movieId,
  ) : _generation = _guard.generation;

  final FavoriteApiService _favorites;
  final MovieRecordApiService _records;
  final RatingApiService _ratings;
  final SessionGuard _guard;
  final String _email;
  final int _generation;
  final int movieId;

  bool? isFavorite;
  bool isLoading = false;
  bool isSaving = false;
  String? errorMessage;
  bool _needsStatusCheck = false;

  bool get isCurrent => !isDisposed && _guard.isCurrent(_generation, _email);

  Future<void> load() async {
    if (!isCurrent || isLoading || isSaving) return;
    isLoading = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      await _sync();
    } catch (_) {
      if (isCurrent) errorMessage = '즐겨찾기 여부를 확인하지 못했습니다.';
    } finally {
      if (isCurrent) {
        isLoading = false;
        notifyIfAlive();
      }
    }
  }

  Future<void> toggle() async {
    if (!isCurrent || isSaving || isLoading || isFavorite == null) return;
    final wasFavorite = isFavorite!;
    isSaving = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      if (_needsStatusCheck) {
        await _reconcile();
        return;
      }
      if (wasFavorite) {
        await _favorites.deleteFavorite(movieId);
      } else {
        await _favorites.addFavorite(movieId);
      }
      if (isCurrent) isFavorite = !wasFavorite;
    } on DioException catch (error) {
      if (!isCurrent) return;
      final code = apiErrorCode(error);
      if ((code == 'FAVORITE409_1' && error.response?.statusCode == 409) ||
          (code == 'FAVORITE404_1' && error.response?.statusCode == 404) ||
          error.response == null) {
        await _reconcile();
        if (isCurrent &&
            error.response == null &&
            errorMessage == null &&
            isFavorite == wasFavorite) {
          errorMessage = '즐겨찾기를 저장하지 못했습니다. 다시 시도해 주세요.';
        }
      } else {
        errorMessage = code == 'MEMBER404_1'
            ? '회원 정보를 찾을 수 없습니다.'
            : '즐겨찾기를 저장하지 못했습니다. 다시 시도해 주세요.';
      }
    } catch (_) {
      if (isCurrent) await _reconcile();
    } finally {
      if (isCurrent) {
        isSaving = false;
        notifyIfAlive();
      }
    }
  }

  Future<void> _reconcile() async {
    _needsStatusCheck = true;
    try {
      await _sync();
    } catch (_) {
      if (isCurrent) errorMessage = '서버 상태를 확인하지 못했습니다. 다시 확인해 주세요.';
    }
  }

  Future<void> _sync() async {
    if (!isCurrent) return;
    final result = await _favorites.checkFavorite(movieId);
    if (!isCurrent) return;
    isFavorite = result;
    _needsStatusCheck = false;
  }

  Future<RatingDto> createRating(
    CreateRatingRequest request, {
    required bool addToFavorites,
  }) async {
    if (!isCurrent || isFavorite == null || isLoading || isSaving) {
      throw StateError('즐겨찾기 상태를 먼저 확인해 주세요.');
    }
    isSaving = true;
    errorMessage = null;
    notifyIfAlive();
    try {
      if (_needsStatusCheck) await _sync();
      if (!isCurrent) throw StateError('로그인 상태가 바뀌었습니다.');
      final rating = isFavorite == true
          ? await _ratings.createRating(request)
          : (await _records.create(
              CreateMovieRecordRequest(request, addToFavorites: addToFavorites),
            )).rating;
      if (isCurrent) await _reconcile();
      return rating;
    } on DioException catch (error) {
      if (isCurrent && apiErrorCode(error) == 'FAVORITE409_1') {
        await _reconcile();
      }
      rethrow;
    } finally {
      if (isCurrent) {
        isSaving = false;
        notifyIfAlive();
      }
    }
  }
}
