import { api, query } from "./api.js";

// Tudo que a aba Community mostra, calculado pelo Phoenix:
//   GET /api/community/stats | most-liked | top-games | top-reviewers
export const LIKE_PERIODS = [
  { id: "week", label: "This week", phrase: "this week" },
  { id: "month", label: "This month", phrase: "this month" },
  { id: "all", label: "All time", phrase: "" }
];

// { members, reviews, likes, averageRating }
export async function getCommunityStats() {
  return api("/community/stats");
}

// [{ review, likes }] — likes = curtidas dentro do periodo; review.likeCount = total.
export async function getMostLikedReviews({ period = "all", limit = 6 } = {}) {
  const data = await api(`/community/most-liked${query({ period, limit })}`);
  return data.items;
}

// { reviews, total } — scope "all" (todos) ou "following" (exige login).
export async function getLatestReviews({ scope = "all", limit = 6, offset = 0 } = {}) {
  return api(`/reviews${query({ scope, limit, offset })}`);
}

// [{ gameId, reviews, likes, average }]
export async function getGamesInConversation({ limit = 5 } = {}) {
  const data = await api(`/community/top-games${query({ limit })}`);
  return data.items;
}

// [{ user: Person, reviews, likes }]
export async function getTopReviewers({ limit = 5 } = {}) {
  const data = await api(`/community/top-reviewers${query({ limit })}`);
  return data.items;
}
