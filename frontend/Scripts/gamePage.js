import { loadGames, getGameById } from "./catalog.js";
import { loadCurrentUser, loginUrl } from "./session.js";
import { listAllReviews, saveReview, deleteReview } from "./reviewStore.js";
import { createReviewCard } from "./reviewCards.js";
import { mountReviewModal } from "./reviewModal.js";

document.addEventListener("DOMContentLoaded", async () => {
  const gameId = new URLSearchParams(window.location.search).get("game");
  const [viewer] = await Promise.all([loadCurrentUser(), loadGames()]);
  const viewerId = viewer?.id ?? null;
  const game = getGameById(gameId);

  if (!game) {
    document.querySelector(".game-content").hidden = true;
    document.getElementById("game-hero").hidden = true;
    document.getElementById("game-reviews").hidden = true;
    document.getElementById("game-not-found").hidden = false;
    document.title = "Game not found — GameAval.io";
    return;
  }

  const setText = (id, value) => {
    document.getElementById(id).textContent = value;
  };

  function renderRating() {
    setText("game-rating", game.ratingAverage === null
      ? "No ratings yet"
      : `${game.ratingAverage.toFixed(1)}/5 (${game.ratingCount.toLocaleString("en-US")} ${game.ratingCount === 1 ? "Review" : "Reviews"})`);
  }

  setText("game-title", game.title);
  setText("game-desc", game.description || "Description coming soon.");
  setText("game-dev", game.developer || "Developer unavailable");
  renderRating();
  setText("game-date", game.releaseDate
    ? new Intl.DateTimeFormat("en-US", { month: "short", day: "numeric", year: "numeric", timeZone: "UTC" }).format(new Date(`${game.releaseDate}T00:00:00Z`))
    : "Release date unavailable");

  const cover = document.getElementById("game-cover-img");
  cover.src = game.images.coverUrl;
  cover.alt = `Cover art for ${game.title}`;
  cover.addEventListener("error", () => {
    document.getElementById("game-cover-figure").classList.add("has-no-image");
  });

  const hero = document.getElementById("game-hero");
  const backgroundUrl = game.images.backgroundUrl || game.images.coverUrl;
  hero.style.backgroundImage = `linear-gradient(180deg, rgba(9, 12, 18, 0.4) 0%, var(--color-bg) 100%), url("${backgroundUrl}")`;

  const tags = document.getElementById("game-tags");
  const labels = [...new Set([...game.genres, ...game.themes])];
  tags.replaceChildren(...labels.map((label, index) => {
    const span = document.createElement("span");
    span.className = index === 0 ? "filter is-active" : "filter";
    span.textContent = label;
    return span;
  }));

  // O modal de review e o mesmo usado no Perfil.
  const list = document.getElementById("reviews-list");
  const count = document.getElementById("reviews-count");
  const empty = document.getElementById("reviews-empty");
  const button = document.getElementById("review-create");
  const feedback = document.getElementById("review-feedback");
  let myReview = null;

  async function renderReviews() {
    const { reviews, total } = await listAllReviews({ gameId: game.id });
    myReview = viewerId ? reviews.find(review => review.userId === viewerId) ?? null : null;
    list.replaceChildren(...reviews.map(review => createReviewCard(review, { currentUserId: viewerId, viewerId })));
    count.textContent = `${total} community review${total === 1 ? "" : "s"}`;
    empty.hidden = total !== 0;
    button.textContent = !viewerId ? "Log in to write a review" : myReview ? "Edit your review" : "Write a review";
  }

  const modal = mountReviewModal({
    onSave: async ({ gameId, rating, title, body }) => {
      await saveReview({ gameId, rating, title, body });
      renderRating();
      await renderReviews();
      feedback.textContent = "Your review was saved.";
      feedback.hidden = false;
    },
    onDelete: async ({ gameId }) => {
      await deleteReview(gameId);
      renderRating();
      await renderReviews();
      feedback.textContent = "Your review was deleted.";
      feedback.hidden = false;
    }
  });

  button.addEventListener("click", () => {
    if (!viewerId) {
      location.href = loginUrl();
      return;
    }
    modal.open({ gameId: game.id, review: myReview });
  });

  try {
    await renderReviews();
  } catch (error) {
    count.textContent = "";
    feedback.textContent = `Could not load reviews: ${error.message}`;
    feedback.hidden = false;
  }

  document.title = `${game.title} — GameAval.io`;
});
