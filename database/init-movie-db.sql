-- Initial schema for a new, empty MovieLog MySQL database.
-- Matches Member, Rating, and Favorite TypeORM entities.

CREATE TABLE IF NOT EXISTS member (
  member_id INT NOT NULL AUTO_INCREMENT,
  email VARCHAR(254) NOT NULL,
  password VARCHAR(60) NOT NULL,
  nickname VARCHAR(50) NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
    ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (member_id),
  UNIQUE KEY UQ_member_email (email),
  UNIQUE KEY UQ_member_nickname (nickname)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS rating (
  rating_id INT NOT NULL AUTO_INCREMENT,
  member_id INT NOT NULL,
  movie_id INT NOT NULL,
  score INT NOT NULL,
  comment TEXT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
    ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (rating_id),
  UNIQUE KEY UQ_rating_member_movie (member_id, movie_id),
  CONSTRAINT fk_rating_member
    FOREIGN KEY (member_id) REFERENCES member (member_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;

CREATE TABLE IF NOT EXISTS favorite (
  favorite_id INT NOT NULL AUTO_INCREMENT,
  member_id INT NOT NULL,
  movie_id INT NOT NULL,
  created_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  updated_at DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
    ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (favorite_id),
  UNIQUE KEY uk_favorite_member_movie (member_id, movie_id),
  CONSTRAINT fk_favorite_member
    FOREIGN KEY (member_id) REFERENCES member (member_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
