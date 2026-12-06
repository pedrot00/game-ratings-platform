import { api } from "./api.js";

// Curtir / descurtir (ambos idempotentes):
//   PUT    /api/reviews/:id/like  -> { liked: true,  likeCount }
//   DELETE /api/reviews/:id/like  -> { liked: false, likeCount }
export async function setLiked(reviewId, liked) {
  return api(`/reviews/${encodeURIComponent(reviewId)}/like`, { method: liked ? "PUT" : "DELETE" });
}
