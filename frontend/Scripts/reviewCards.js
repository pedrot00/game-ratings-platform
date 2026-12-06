import { getGameById } from "./catalog.js";
import { createLikeButton } from "./likeButton.js";
import { make } from "./dom.js";

// viewerId: quem esta logado (curtidas). currentUserId: dono da pagina (editar).
// onLikeChange(liked, count) deixa a pagina reagir a uma curtida.
// O autor vem pronto da API em review.author.
export function createReviewCard(review, { currentUserId, onEdit, viewerId = null, onLikeChange } = {}) {
  const user = review.author;
  const game = getGameById(review.gameId);
  const item = make("li", "review-item");
  const article = make("article", "review-card");
  if (currentUserId && review.userId === currentUserId) article.classList.add("review-card--mine");

  const header = make("div", "review-card-header");
  const identity = make("div", "review-author");
  const avatar = make("span", "review-avatar", (user?.displayName || "?").slice(0, 1).toUpperCase());
  avatar.setAttribute("aria-hidden", "true");
  const names = make("div", "review-author-text");
  const authorLink = make("a", "review-author-link", user?.displayName || "Unknown user");
  authorLink.href = `profilePage.html?user=${encodeURIComponent(review.userId)}`;
  names.append(authorLink);
  names.append(make("span", "review-handle", `@${user?.username || "unknown"}`));
  identity.append(avatar, names);

  const date = make("time", "review-date", new Intl.DateTimeFormat("en-US", {
    month: "short", day: "numeric", year: "numeric", timeZone: "UTC"
  }).format(new Date(review.createdAt)));
  date.dateTime = review.createdAt;
  header.append(identity, date);

  const gameLink = make("a", "review-game", game?.title || "Unknown game");
  gameLink.href = `gamePage.html?game=${encodeURIComponent(review.gameId)}`;

  const stars = make("div", "review-card-rating", "★".repeat(review.rating) + "☆".repeat(5 - review.rating));
  stars.setAttribute("role", "img");
  stars.setAttribute("aria-label", `${review.rating} out of 5 stars`);

  const heading = make("h3", "review-title", review.title);
  const body = make("p", "review-body", review.body);
  article.append(header, gameLink, stars, heading, body);

  // Rodape: curtir a esquerda; "Edited review" e "Edit review" a direita.
  const footer = make("div", "review-card-footer");
  footer.append(createLikeButton({ review, viewerId, onChange: onLikeChange }));
  const actions = make("div", "review-card-actions");
  if (review.updatedAt !== review.createdAt) {
    actions.append(make("span", "review-edited", "Edited review"));
  }
  if (typeof onEdit === "function" && currentUserId && review.userId === currentUserId) {
    const edit = make("button", "review-card-edit", "Edit review");
    edit.type = "button";
    edit.setAttribute("aria-label", `Edit your review of ${game?.title || "this game"}`);
    edit.addEventListener("click", () => onEdit(review));
    actions.append(edit);
  }
  if (actions.children.length) footer.append(actions);
  article.append(footer);
  item.append(article);
  return item;
}
