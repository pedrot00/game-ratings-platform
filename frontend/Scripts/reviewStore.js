import { api, fetchAll, query } from "./api.js";
import { updateGameRating } from "./catalog.js";

// Reviews vindas do Phoenix. Cada review ja traz author, likeCount e likedByMe.
//   GET /api/reviews?gameId=&userId=&scope=&limit=&offset=
//   PUT /api/games/:id/review   (cria ou edita a review do usuario logado)
//   DELETE /api/games/:id/review (apaga a review do usuario logado)
export async function listReviews({ gameId, userId, scope, limit = 100, offset } = {}) {
  return api(`/reviews${query({ gameId, userId, scope, limit, offset })}`);
}

// Todas as reviews de um jogo ou de um usuario, sem o corte de 100 por pagina.
export async function listAllReviews({ gameId, userId } = {}) {
  return fetchAll("/reviews", "reviews", { gameId, userId });
}

export async function saveReview({ gameId, rating, title, body }) {
  const data = await api(`/games/${encodeURIComponent(gameId)}/review`, {
    method: "PUT",
    body: { rating, title, body }
  });
  updateGameRating(data.game);
  return data;
}

// Apaga a review do usuario logado e atualiza a media do jogo no catalogo em memoria.
export async function deleteReview(gameId) {
  const data = await api(`/games/${encodeURIComponent(gameId)}/review`, { method: "DELETE" });
  updateGameRating(data.game);
  return data;
}
