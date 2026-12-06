import { api, query } from "./api.js";

// Seguir / deixar de seguir (ambos idempotentes):
//   PUT    /api/users/:id/follow  -> { following: true,  followerCount }
//   DELETE /api/users/:id/follow  -> { following: false, followerCount }
export async function setFollowing(userId, following) {
  return api(`/users/${encodeURIComponent(userId)}/follow`, { method: following ? "PUT" : "DELETE" });
}

// Listas de pessoas (cada uma traz followedByMe): { users: [...], total }
// Sem limit a API devolve a lista inteira.
export async function listFollowing(userId, { limit } = {}) {
  return api(`/users/${encodeURIComponent(userId)}/following${query({ limit })}`);
}

export async function listFollowers(userId, { limit } = {}) {
  return api(`/users/${encodeURIComponent(userId)}/followers${query({ limit })}`);
}
