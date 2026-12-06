// Previa do feed na pagina inicial. Modulo separado de mainPage.js:
// se falhar, o restante da home continua funcionando.
import { loadGames } from "./catalog.js";
import { loadCurrentUser } from "./session.js";
import { getUser } from "./userStore.js";
import { getFeed } from "./activityStore.js";
import { createActivityCard } from "./activityCards.js";

const PREVIEW_LIMIT = 6;

document.addEventListener("DOMContentLoaded", async () => {
  const list = document.getElementById("activity-preview-list");
  const empty = document.getElementById("activity-preview-empty");
  const emptyText = document.getElementById("activity-preview-empty-text");
  if (!list || !empty || !emptyText) return;

  const [viewer] = await Promise.all([loadCurrentUser(), loadGames()]);
  if (!viewer) {
    list.replaceChildren();
    empty.hidden = false;
    emptyText.textContent = "Log in to see reviews from the players you follow.";
    return;
  }

  const [{ reviews }, me] = await Promise.all([getFeed({ limit: PREVIEW_LIMIT }), getUser(viewer.id)]);
  list.replaceChildren(...reviews.map(review => createActivityCard(review, { compact: true, viewerId: viewer.id })));
  empty.hidden = reviews.length > 0;
  if (!reviews.length) {
    emptyText.textContent = me?.followingCount
      ? "The players you follow haven't posted anything yet."
      : "Follow other players to see their reviews and ratings here.";
  }
});
