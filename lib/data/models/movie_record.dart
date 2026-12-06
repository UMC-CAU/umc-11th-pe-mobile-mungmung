import 'favorite_response_dto.dart';
import 'rating_dto.dart';
import 'rating_request.dart';

class CreateMovieRecordRequest {
  const CreateMovieRecordRequest(this.rating, {required this.addToFavorites});

  final CreateRatingRequest rating;
  final bool addToFavorites;

  Map<String, dynamic> toJson() => {
    ...rating.toJson(),
    'addToFavorites': addToFavorites,
  };
}

class MovieRecord {
  const MovieRecord({required this.rating, required this.favorite});

  final RatingDto rating;
  final FavoriteResponseDto? favorite;

  factory MovieRecord.fromJson(Object? value) {
    final json = value as Map<String, dynamic>;
    final favorite = json['favorite'];
    return MovieRecord(
      rating: RatingDto.fromJson(json['rating'] as Map<String, dynamic>),
      favorite: favorite == null
          ? null
          : FavoriteResponseDto.fromJson(favorite),
    );
  }
}
