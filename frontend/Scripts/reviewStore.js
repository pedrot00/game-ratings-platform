import { api, query } from "./api.js";
import { updateGameRating } from "./catalog.js";

// Reviews vindas do Phoenix. Cada review ja traz author, likeCount e likedByMe.
//   GET /api/reviews?gameId=&userId=&scope=&limit=&offset=
//   PUT /api/games/:id/review   (cria ou edita a review do usuario logado)
export async function listReviews({ gameId, userId, scope, limit = 100, offset } = {}) {
  return api(`/reviews${query({ gameId, userId, scope, limit, offset })}`);
}

export async function saveReview({ gameId, rating, title, body }) {
  const data = await api(`/games/${encodeURIComponent(gameId)}/review`, {
    method: "PUT",
    body: { rating, title, body }
  });
  updateGameRating(data.game);
  return data;
}
