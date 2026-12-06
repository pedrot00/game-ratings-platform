import { loadGames, getGameById } from "./catalog.js";
import { loadCurrentUser, loginUrl } from "./session.js";
import { createReviewCard } from "./reviewCards.js";
import { createPersonRow } from "./activityCards.js";
import { LIKE_EVENT, formatLikes } from "./likeButton.js";
import {
  LIKE_PERIODS, getCommunityStats, getMostLikedReviews, getLatestReviews,
  getGamesInConversation, getTopReviewers
} from "./communityStore.js";
import { make } from "./dom.js";

const LIKED_LIMIT = 6;
const LATEST_PAGE_SIZE = 6;
const SIDE_LIMIT = 5;

const LATEST_TABS = [
  { id: "everyone", label: "Everyone" },
  { id: "following", label: "People you follow" }
];

const byId = id => document.getElementById(id);
const plural = (count, word) => `${count} ${word}${count === 1 ? "" : "s"}`;

// Grupo de botoes de filtro (mesmo visual da pagina Activity).
function mountTabs(container, tabs, initial, onSelect) {
  let current = initial;
  const buttons = new Map();
  const paint = () => {
    for (const [id, button] of buttons) {
      button.classList.toggle("is-active", id === current);
      button.setAttribute("aria-pressed", String(id === current));
    }
  };
  for (const tab of tabs) {
    const button = make("button", "filter", tab.label);
    button.type = "button";
    button.addEventListener("click", () => {
      if (current === tab.id) return;
      current = tab.id;
      paint();
      onSelect(current);
    });
    buttons.set(tab.id, button);
    container.append(button);
  }
  paint();
  return { get value() { return current; } };
}

// Linha de jogo (capa + titulo + detalhe), com o visual de "Popular with your circle".
function createGameRow(gameId, detail) {
  const game = getGameById(gameId);
  const item = make("li", "popular-item");
  if (!game) return item;
  const cover = make("a", "popular-cover");
  cover.href = `gamePage.html?game=${encodeURIComponent(game.id)}`;
  cover.setAttribute("aria-label", `View ${game.title}`);
  const image = document.createElement("img");
  image.src = game.images.coverUrl;
  image.alt = "";
  image.loading = "lazy";
  image.addEventListener("error", () => cover.classList.add("has-no-image"));
  cover.append(image);
  const text = make("div", "popular-text");
  const title = make("a", "popular-title", game.title);
  title.href = cover.href;
  text.append(title, make("span", "popular-meta", detail));
  item.append(cover, text);
  return item;
}

document.addEventListener("DOMContentLoaded", async () => {
  const likedList = byId("liked-list");
  const likedEmpty = byId("liked-empty");
  const latestList = byId("latest-list");
  const latestEmpty = byId("latest-empty");
  const latestMore = byId("latest-more");
  const feedback = byId("community-feedback");
  let latestReviews = [];
  let latestTotal = 0;

  const [viewer] = await Promise.all([loadCurrentUser(), loadGames()]);
  const viewerId = viewer?.id ?? null;

  const periodLabel = id => LIKE_PERIODS.find(period => period.id === id) ?? LIKE_PERIODS.at(-1);
  const rankNote = (likes, period) => [formatLikes(likes), periodLabel(period).phrase].filter(Boolean).join(" ");
  const showError = error => {
    feedback.textContent = `Could not load part of this page: ${error.message}`;
    feedback.hidden = false;
  };

  async function renderStats() {
    const stats = await getCommunityStats();
    byId("stat-members").textContent = stats.members.toLocaleString("en-US");
    byId("stat-reviews").textContent = stats.reviews.toLocaleString("en-US");
    byId("stat-likes").textContent = stats.likes.toLocaleString("en-US");
    byId("stat-rating").textContent = stats.averageRating === null ? "—" : `★ ${stats.averageRating.toFixed(1)}`;
  }

  // Curtir muda totais e ranking de pessoas, mas nao reordena as listas:
  // os cards ficam onde estao e so a contagem muda (nada pula debaixo do mouse).
  function onLikeChange() {
    renderStats().catch(showError);
    renderReviewers().catch(showError);
  }

  // ---- Reviews mais curtidas
  const likedTabs = mountTabs(byId("liked-filters"), LIKE_PERIODS, "all", () => renderLiked().catch(showError));

  async function renderLiked() {
    const period = likedTabs.value;
    const items = await getMostLikedReviews({ period, limit: LIKED_LIMIT });
    byId("liked-description").textContent = period === "all"
      ? "Ranked by total likes."
      : `Ranked by likes received ${periodLabel(period).phrase}.`;
    byId("liked-count").textContent = items.length ? `top ${items.length}` : "";

    likedList.replaceChildren(...items.map(({ review, likes }, index) => {
      const card = createReviewCard(review, { currentUserId: viewerId, viewerId, onLikeChange });
      const article = card.querySelector(".review-card");
      if (index === 0) article.classList.add("review-card--top");
      const ribbon = make("div", "community-ribbon");
      ribbon.dataset.reviewId = review.id;
      ribbon.append(make("span", "community-rank", `#${index + 1}`), make("span", "community-rank-note", rankNote(likes, period)));
      article.prepend(ribbon);
      return card;
    }));

    likedEmpty.hidden = items.length > 0;
    if (!items.length) {
      byId("liked-empty-title").textContent = `No likes ${periodLabel(period).phrase}`.trim();
      byId("liked-empty-text").textContent = "Like a review below and it will show up here. Try \"All time\" to see older favorites.";
    }
  }

  // O texto "N likes esta semana" acompanha as curtidas dadas nesta pagina:
  // pede o ranking de novo ao servidor e atualiza so o texto, sem reordenar.
  document.addEventListener(LIKE_EVENT, async event => {
    const ribbons = [...likedList.querySelectorAll(".community-ribbon")]
      .filter(ribbon => ribbon.dataset.reviewId === event.detail.reviewId);
    if (!ribbons.length) return;
    const period = likedTabs.value;
    try {
      const items = await getMostLikedReviews({ period, limit: 100 });
      const likes = items.find(item => item.review.id === event.detail.reviewId)?.likes ?? 0;
      for (const ribbon of ribbons) ribbon.querySelector(".community-rank-note").textContent = rankNote(likes, period);
    } catch (error) {
      console.error("Could not refresh ranking:", error);
    }
  });

  // ---- Reviews mais recentes
  const latestTabs = mountTabs(byId("latest-filters"), LATEST_TABS, "everyone", () => renderLatest().catch(showError));
  // "Show more" busca so a proxima pagina (offset) e junta as reviews na lista.
  latestMore.addEventListener("click", () => renderLatest({ append: true }).catch(showError));

  async function renderLatest({ append = false } = {}) {
    const following = latestTabs.value === "following";
    if (following && !viewerId) {
      latestList.replaceChildren();
      byId("latest-count").textContent = "";
      latestMore.hidden = true;
      latestEmpty.hidden = false;
      byId("latest-empty-title").textContent = "Log in to see your circle";
      const text = byId("latest-empty-text");
      text.textContent = "Reviews from the players you follow show up here. ";
      const link = make("a", "", "Log In");
      link.href = loginUrl();
      text.append(link);
      return;
    }

    const page = await getLatestReviews({
      scope: following ? "following" : "all",
      limit: LATEST_PAGE_SIZE,
      offset: append ? latestReviews.length : 0
    });
    latestReviews = append ? [...latestReviews, ...page.reviews] : page.reviews;
    latestTotal = page.total;
    const total = latestTotal;
    latestList.replaceChildren(...latestReviews.map(review => createReviewCard(review, { currentUserId: viewerId, viewerId, onLikeChange })));
    byId("latest-count").textContent = total ? plural(total, "review") : "";

    latestEmpty.hidden = total > 0;
    if (!total) {
      byId("latest-empty-title").textContent = following ? "Nothing from your circle yet" : "No reviews yet";
      byId("latest-empty-text").textContent = following
        ? "Follow a few players from the Top reviewers list and their reviews will show up here."
        : "Be the first to review a game.";
    }
    const remaining = total - latestReviews.length;
    latestMore.hidden = remaining <= 0;
    latestMore.textContent = `Show more (${remaining} left)`;
  }

  // ---- Painel lateral
  async function renderGames() {
    const games = await getGamesInConversation({ limit: SIDE_LIMIT });
    byId("community-games").replaceChildren(...games.map(stat =>
      createGameRow(stat.gameId, `${plural(stat.reviews, "review")} · ★ ${stat.average.toFixed(1)}`)));
    byId("community-games-panel").hidden = games.length === 0;
  }

  function onFollowChange() {
    // Seguir ou deixar de seguir muda o filtro "People you follow".
    renderLatest().catch(showError);
  }

  async function renderReviewers() {
    const items = await getTopReviewers({ limit: SIDE_LIMIT });
    const rows = items.map(({ user, reviews, likes }) => createPersonRow(user, {
      viewerId,
      note: `${formatLikes(likes)} · ${plural(reviews, "review")}`,
      onChange: onFollowChange
    }));
    byId("community-reviewers").replaceChildren(...rows);
    byId("community-reviewers-panel").hidden = rows.length === 0;
  }

  await Promise.all([renderStats(), renderLiked(), renderLatest(), renderGames(), renderReviewers()]
    .map(promise => promise.catch(showError)));

  document.querySelectorAll('a[href="#"]').forEach(link => {
    link.addEventListener("click", event => event.preventDefault());
  });
});
