import { getReviews } from "./reviewStore.js";
import { getFollowingIds } from "./followStore.js";

// Atividade = reviews (com a nota) publicadas por quem o usuario segue.
// Na integracao, o Phoenix devolve isto pronto em GET /api/feed?limit=
const time = activity => Date.parse(activity.at);

export function getActivities({ userIds }) {
  const authors = new Set(userIds);
  const items = [];
  for (const review of getReviews()) {
    if (!authors.has(review.userId)) continue;
    items.push({
      id: `review:${review.id}`, type: "review", reviewId: review.id, userId: review.userId, gameId: review.gameId,
      at: review.createdAt, rating: review.rating, title: review.title, body: review.body,
      edited: review.updatedAt !== review.createdAt
    });
  }
  return items.sort((a, b) => time(b) - time(a) || a.id.localeCompare(b.id));
}

// Feed de um usuario = reviews de quem ele segue (nunca as proprias).
export function getFeedForUser(userId, { limit } = {}) {
  const items = getActivities({ userIds: getFollowingIds(userId) });
  return typeof limit === "number" ? items.slice(0, limit) : items;
}

// Jogos mais avaliados entre as pessoas seguidas ("players" = quem avaliou o jogo).
export function getPopularGames(userId, limit = 4) {
  const stats = new Map();
  for (const item of getActivities({ userIds: getFollowingIds(userId) })) {
    const entry = stats.get(item.gameId) ?? { gameId: item.gameId, players: new Set(), ratings: [] };
    entry.players.add(item.userId);
    entry.ratings.push(item.rating);
    stats.set(item.gameId, entry);
  }
  return [...stats.values()]
    .map(entry => ({
      gameId: entry.gameId,
      players: entry.players.size,
      average: entry.ratings.reduce((sum, value) => sum + value, 0) / entry.ratings.length
    }))
    .sort((a, b) => b.players - a.players || b.average - a.average || a.gameId.localeCompare(b.gameId))
    .slice(0, limit);
}
