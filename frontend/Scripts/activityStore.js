import { api, query } from "./api.js";

// Atividade = reviews de quem o usuario logado segue (nunca as proprias).
// Exige login: GET /api/reviews?scope=following -> { reviews, total, limit, offset }
export async function getFeed({ limit = 12, offset = 0 } = {}) {
  return api(`/reviews${query({ scope: "following", limit, offset })}`);
}

// "Popular with your circle": { items: [{ gameId, players, average }] }
export async function getPopularGames(limit = 4) {
  const data = await api(`/me/popular-games${query({ limit })}`);
  return data.items;
}

// Jogadores sugeridos: { users: [{ ...Person, reviewCount }] }
export async function getSuggestedUsers(limit = 4) {
  const data = await api(`/me/suggested-users${query({ limit })}`);
  return data.users;
}
