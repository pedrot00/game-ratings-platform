import { loadGames, getGames, getGameById } from "./catalog.js";
import { loadCurrentUser, loginUrl } from "./session.js";
import { getUser } from "./userStore.js";
import { listAllReviews, saveReview, deleteReview } from "./reviewStore.js";
import { createReviewCard } from "./reviewCards.js";
import { mountReviewModal } from "./reviewModal.js";
import { make } from "./dom.js";

function displayDate(date) {
  return new Intl.DateTimeFormat("en-US", { month: "long", year: "numeric", timeZone: "UTC" })
    .format(new Date(`${date}T00:00:00Z`));
}

function createGameTile(review, { onEdit, isOwner }) {
  const game = getGameById(review.gameId);
  const li = make("li", "profile-game-tile");
  if (!game) return li;
  const link = make("a", "profile-game-cover");
  link.href = `gamePage.html?game=${encodeURIComponent(game.id)}`;
  link.setAttribute("aria-label", `View ${game.title}`);
  const image = document.createElement("img");
  image.src = game.images.coverUrl;
  image.alt = "";
  image.loading = "lazy";
  const fallback = make("span", "profile-game-fallback", game.title);
  image.addEventListener("error", () => link.classList.add("has-no-image"));
  link.append(image, fallback);
  const meta = make("div", "profile-game-info");
  const name = make("a", "profile-game-name", game.title);
  name.href = link.href;
  const stars = make("span", "profile-game-stars", `${"★".repeat(review.rating)}${"☆".repeat(5 - review.rating)}`);
  stars.setAttribute("aria-label", `${review.rating} out of 5 stars`);
  meta.append(name, stars);
  if (isOwner) {
    const button = make("button", "profile-text-action", "Edit review");
    button.type = "button";
    button.addEventListener("click", () => onEdit(review));
    meta.append(button);
  }
  li.append(link, meta);
  return li;
}

document.addEventListener("DOMContentLoaded", async () => {
  const params = new URLSearchParams(window.location.search);
  const [viewer] = await Promise.all([loadCurrentUser(), loadGames()]);
  const viewerId = viewer?.id ?? null;

  // Sem ?user= mostra o proprio perfil; visitante vai para o login.
  const requestedId = params.get("user") || viewerId;
  if (!requestedId) {
    location.href = loginUrl();
    return;
  }

  const user = await getUser(requestedId);
  const page = document.getElementById("profile-page-content");
  if (!user) {
    page.hidden = true;
    document.getElementById("profile-not-found").hidden = false;
    document.title = "Profile not found — GameAval.io";
    return;
  }

  const isOwner = viewerId === user.id;
  const set = (id, value) => { document.getElementById(id).textContent = value; };
  set("profile-name", user.displayName);
  set("profile-handle", `@${user.username}`);
  set("profile-bio", user.bio || "No biography yet.");
  set("profile-joined", `Member since ${displayDate(user.joinedAt)}`);
  set("profile-avatar", user.displayName.slice(0, 1).toUpperCase());
  document.getElementById("profile-owner-actions").hidden = !isOwner;
  document.title = `${user.displayName} (@${user.username}) — GameAval.io`;

  const chooser = document.getElementById("profile-game-dialog");
  const chooserForm = document.getElementById("profile-game-form");
  const chooserSelect = document.getElementById("profile-game-select");
  const chooserCancel = document.getElementById("profile-game-cancel");
  const feedback = document.getElementById("profile-feedback");
  const sort = document.getElementById("profile-sort");
  let reviews = [];

  const modal = isOwner ? mountReviewModal({
    async onSave({ gameId, rating, title, body }) {
      await saveReview({ gameId, rating, title, body });
      await load();
      feedback.textContent = "Your review was saved.";
      feedback.hidden = false;
    },
    async onDelete({ gameId }) {
      await deleteReview(gameId);
      await load();
      feedback.textContent = "Your review was deleted.";
      feedback.hidden = false;
    }
  }) : null;

  function editReview(review) {
    if (isOwner) modal.open({ gameId: review.gameId, review });
  }

  async function load() {
    ({ reviews } = await listAllReviews({ userId: user.id }));
    render();
  }

  // Estatisticas e ordenacao continuam calculadas aqui, sobre as reviews do usuario.
  function render() {
    const scored = reviews.reduce((sum, review) => sum + review.rating, 0);
    set("profile-total-reviews", String(reviews.length));
    set("profile-total-games", String(new Set(reviews.map(review => review.gameId)).size));
    set("profile-average", reviews.length ? (scored / reviews.length).toFixed(1) : "—");
    set("profile-reviews-count", `${reviews.length} review${reviews.length === 1 ? "" : "s"}`);
    const sorted = [...reviews].sort((a, b) => {
      if (sort.value === "highest") return b.rating - a.rating || b.createdAt.localeCompare(a.createdAt);
      if (sort.value === "game") return (getGameById(a.gameId)?.title || "").localeCompare(getGameById(b.gameId)?.title || "");
      return b.createdAt.localeCompare(a.createdAt);
    });
    document.getElementById("profile-reviews-list").replaceChildren(
      ...sorted.map(review => createReviewCard(review, {
        currentUserId: isOwner ? viewerId : null, viewerId, onEdit: isOwner ? editReview : undefined
      }))
    );
    document.getElementById("profile-review-empty").hidden = reviews.length > 0;
    document.getElementById("profile-game-grid").replaceChildren(
      ...sorted.map(review => createGameTile(review, { isOwner, onEdit: editReview }))
    );
    document.getElementById("profile-game-empty").hidden = reviews.length > 0;
  }

  sort.addEventListener("change", render);
  if (isOwner) {
    for (const game of [...getGames()].sort((a, b) => a.title.localeCompare(b.title))) {
      const option = document.createElement("option");
      option.value = game.id;
      option.textContent = game.title;
      chooserSelect.append(option);
    }
    document.getElementById("profile-new-review").addEventListener("click", () => {
      chooserForm.reset();
      chooser.showModal();
      chooserSelect.focus();
    });
    chooserCancel.addEventListener("click", () => chooser.close());
    chooser.addEventListener("click", event => { if (event.target === chooser) chooser.close(); });
    chooserForm.addEventListener("submit", event => {
      event.preventDefault();
      if (!chooserForm.reportValidity()) return;
      const gameId = chooserSelect.value;
      const existing = reviews.find(review => review.gameId === gameId) ?? null;
      chooser.close();
      modal.open({ gameId, review: existing });
    });
  }

  try {
    await load();
  } catch (error) {
    feedback.textContent = `Could not load reviews: ${error.message}`;
    feedback.hidden = false;
  }

  // Seguir usuarios: carregado sob demanda; se falhar, o perfil continua funcionando.
  import("./profileFollow.js")
    .then(({ mountProfileFollow }) => mountProfileFollow({
      user, isOwner, viewerId,
      onSaved: message => { feedback.textContent = message; feedback.hidden = false; }
    }))
    .catch(error => console.error("Follow system failed to load:", error));
});
