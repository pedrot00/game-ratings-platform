import { api } from "./api.js";

// Perfil publico: { id, username, displayName, bio, joinedAt, followerCount, followingCount, followedByMe }
// Devolve null quando o usuario nao existe (404).
export async function getUser(userId) {
  try {
    const data = await api(`/users/${encodeURIComponent(userId)}`);
    return data.user;
  } catch (error) {
    if (error.status === 404) return null;
    throw error;
  }
}

// Somente displayName e bio podem ser alterados (PATCH /api/me).
export async function updateProfile({ displayName, bio }) {
  const data = await api("/me", { method: "PATCH", body: { displayName, bio } });
  return data.user;
}
