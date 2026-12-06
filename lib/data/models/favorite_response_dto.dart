class FavoriteResponseDto {
  const FavoriteResponseDto({
    required this.favoriteId,
    required this.movieId,
    required this.createdAt,
  });

  final int favoriteId;
  final int movieId;
  final DateTime createdAt;

  factory FavoriteResponseDto.fromJson(Object? value) {
    final json = value as Map<String, dynamic>;
    return FavoriteResponseDto(
      favoriteId: json['favoriteId'] as int,
      movieId: json['movieId'] as int,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
