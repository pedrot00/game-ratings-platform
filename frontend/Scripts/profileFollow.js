// Seguir/deixar de seguir no perfil + listas de seguindo/seguidores.
// Carregado sob demanda por profilePage.js: se falhar, o perfil continua funcionando.
import { listFollowers, listFollowing } from "./followStore.js";
import { createFollowButton } from "./followButton.js";
import { createPersonRow } from "./activityCards.js";

const make = (tag, className = "", content = "") => {
  const element = document.createElement(tag);
  if (className) element.className = className;
  element.textContent = content;
  return element;
};

export function mountProfileFollow({ user, isOwner, viewerId, onSaved }) {
  const slot = document.getElementById("profile-follow-slot");
  const tabsHost = document.getElementById("profile-people-tabs");
  const list = document.getElementById("profile-people-list");
  const empty = document.getElementById("profile-people-empty");
  const followingCount = document.getElementById("profile-following-count");
  const followersCount = document.getElementById("profile-followers-count");
  if (!slot || !tabsHost || !list || !empty || !followingCount || !followersCount) return;

  const tabDefs = [{ id: "following", label: "Following" }, { id: "followers", label: "Followers" }];
  let tab = "following";
  let people = { following: [], followers: [] };
  const tabs = new Map();
  for (const def of tabDefs) {
    const button = make("button", "filter", def.label);
    button.type = "button";
    button.addEventListener("click", () => { tab = def.id; render(); });
    tabs.set(def.id, { button, label: def.label });
    tabsHost.append(button);
  }

  document.querySelectorAll("[data-people-tab]").forEach(link => {
    link.addEventListener("click", () => {
      tab = link.dataset.peopleTab;
      render();
      document.getElementById("profile-people")?.scrollIntoView({ block: "start" });
    });
  });

  function notify(person) {
    return following => {
      onSaved?.(following ? `You are now following ${person.displayName}.` : `You unfollowed ${person.displayName}.`);
      load();
    };
  }

  // O dono do perfil nao segue a si mesmo: so os outros perfis mostram o botao.
  slot.hidden = isOwner;
  if (!isOwner) slot.append(createFollowButton({ target: user, viewerId, onChange: notify(user) }));

  async function load() {
    try {
      const [following, followers] = await Promise.all([listFollowing(user.id), listFollowers(user.id)]);
      people = { following: following.users, followers: followers.users };
      render();
    } catch (error) {
      console.error("Could not load followers:", error);
    }
  }

  function render() {
    followingCount.textContent = String(people.following.length);
    followersCount.textContent = String(people.followers.length);
    for (const [id, entry] of tabs) {
      entry.button.textContent = `${entry.label} (${people[id].length})`;
      entry.button.classList.toggle("is-active", id === tab);
      entry.button.setAttribute("aria-pressed", String(id === tab));
    }
    const shown = people[tab];
    list.replaceChildren(...shown.map(person => createPersonRow(person, { viewerId, onChange: notify(person) })));
    empty.hidden = shown.length > 0;
    empty.textContent = tab === "following"
      ? "Not following anyone yet."
      : "No followers yet.";
  }

  followingCount.textContent = String(user.followingCount);
  followersCount.textContent = String(user.followerCount);
  load();
}
