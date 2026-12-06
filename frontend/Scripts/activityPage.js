import { loadGames, getGameById } from "./catalog.js";
import { loadCurrentUser, loginUrl } from "./session.js";
import { listFollowing } from "./followStore.js";
import { getFeed, getPopularGames, getSuggestedUsers } from "./activityStore.js";
import { createActivityCard, createPersonRow, formatDayLabel } from "./activityCards.js";

const PAGE_SIZE = 12;
const SUGGESTION_LIMIT = 4;

const make = (tag, className = "", content = "") => {
  const element = document.createElement(tag);
  if (className) element.className = className;
  element.textContent = content;
  return element;
};
const plural = (count, word) => `${count} ${word}${count === 1 ? "" : "s"}`;
const byId = id => document.getElementById(id);

function createPopularItem(stat) {
  const game = getGameById(stat.gameId);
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
  const meta = stat.average === null
    ? plural(stat.players, "player")
    : `${plural(stat.players, "player")} · ★ ${stat.average.toFixed(1)}`;
  text.append(title, make("span", "popular-meta", meta));
  item.append(cover, text);
  return item;
}

document.addEventListener("DOMContentLoaded", async () => {
  const groups = byId("activity-groups");
  const count = byId("activity-count");
  const empty = byId("activity-empty");
  const emptyTitle = byId("activity-empty-title");
  const emptyText = byId("activity-empty-text");
  const more = byId("activity-more");
  const feedback = byId("activity-feedback");

  const [viewer] = await Promise.all([loadCurrentUser(), loadGames()]);

  // O feed e pessoal: visitante ve um convite para entrar.
  if (!viewer) {
    groups.replaceChildren();
    more.hidden = true;
    empty.hidden = false;
    emptyTitle.textContent = "Log in to see your feed";
    emptyText.textContent = "Your feed shows the latest reviews from the players you follow.";
    const link = make("a", "review-button-primary", "Log In");
    link.href = loginUrl();
    emptyText.append(document.createElement("br"), link);
    byId("activity-following-empty").hidden = false;
    byId("activity-suggested-panel").hidden = true;
    byId("activity-popular-panel").hidden = true;
    return;
  }

  const viewerId = viewer.id;
  let feed = [];
  let feedTotal = 0;
  let followingIds = [];

  more.addEventListener("click", async () => {
    more.disabled = true;
    try {
      const page = await getFeed({ limit: PAGE_SIZE, offset: feed.length });
      feed = [...feed, ...page.reviews];
      feedTotal = page.total;
      renderFeed();
    } finally {
      more.disabled = false;
    }
  });

  function onFollowChange(person) {
    return following => {
      feedback.textContent = following ? `You are now following ${person.displayName}.` : `You unfollowed ${person.displayName}.`;
      feedback.hidden = false;
      load();
    };
  }

  function renderFeed() {
    const sections = [];
    let currentLabel = null;
    let currentList = null;
    for (const review of feed) {
      const label = formatDayLabel(review.createdAt);
      if (label !== currentLabel) {
        currentLabel = label;
        const section = make("section", "activity-day");
        const heading = make("h3", "activity-day-title", label);
        currentList = make("ul", "activity-list");
        currentList.setAttribute("aria-label", `Activity from ${label}`);
        section.append(heading, currentList);
        sections.push(section);
      }
      currentList.append(createActivityCard(review, { viewerId }));
    }
    groups.replaceChildren(...sections);
    count.textContent = feedTotal ? plural(feedTotal, "update") : "";

    empty.hidden = feedTotal > 0;
    if (!feedTotal) {
      if (!followingIds.length) {
        emptyTitle.textContent = "You're not following anyone yet";
        emptyText.textContent = "Follow a few players from the suggestions on this page and their reviews will show up here.";
      } else {
        emptyTitle.textContent = "Nothing here yet";
        emptyText.textContent = "The players you follow haven't posted any reviews yet.";
      }
    }
    const remaining = feedTotal - feed.length;
    more.hidden = remaining <= 0;
    more.textContent = `Load more (${remaining} left)`;
  }

  function renderPeople(following, suggested, popular) {
    byId("activity-following-count").textContent = String(following.length);
    byId("activity-following").replaceChildren(
      ...following.map(person => createPersonRow(person, { viewerId, onChange: onFollowChange(person) }))
    );
    byId("activity-following-empty").hidden = following.length > 0;

    byId("activity-suggested").replaceChildren(
      ...suggested.map(user => createPersonRow(user, {
        viewerId, note: plural(user.reviewCount, "review"), onChange: onFollowChange(user)
      }))
    );
    byId("activity-suggested-panel").hidden = suggested.length === 0;

    byId("activity-popular").replaceChildren(...popular.map(createPopularItem));
    byId("activity-popular-panel").hidden = popular.length === 0;
  }

  // Recarrega tudo (feed volta para a primeira pagina): usado no inicio e apos seguir alguem.
  async function load() {
    try {
      const [page, following, suggested, popular] = await Promise.all([
        getFeed({ limit: PAGE_SIZE }),
        listFollowing(viewerId),
        getSuggestedUsers(SUGGESTION_LIMIT),
        getPopularGames()
      ]);
      feed = page.reviews;
      feedTotal = page.total;
      followingIds = following.users.map(person => person.id);
      renderFeed();
      renderPeople(following.users, suggested, popular);
    } catch (error) {
      feedback.textContent = `Could not load your feed: ${error.message}`;
      feedback.hidden = false;
    }
  }
  await load();

  document.querySelectorAll('a[href="#"]').forEach(link => {
    link.addEventListener("click", event => event.preventDefault());
  });
});
