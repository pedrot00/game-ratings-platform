import { setFollowing } from "./followStore.js";
import { loginUrl } from "./session.js";

const make = (tag, className = "", content = "") => {
  const element = document.createElement(tag);
  if (className) element.className = className;
  element.textContent = content;
  return element;
};

// Botao Follow/Following reutilizado no perfil e no feed.
// target: a pessoa (vem da API com followedByMe). Visitante que clica vai para o login.
// onChange(following, followerCount) deixa a pagina decidir o que re-renderizar.
export function createFollowButton({ target, viewerId = null, small = false, onChange } = {}) {
  let following = Boolean(target.followedByMe);
  const button = make("button", "follow-btn");
  button.type = "button";
  if (small) button.classList.add("follow-btn--small");
  const idle = make("span", "follow-label follow-label--idle");
  const hover = make("span", "follow-label follow-label--hover");
  button.append(idle, hover);

  function paint() {
    button.classList.toggle("review-button-primary", !following);
    button.classList.toggle("review-button-secondary", following);
    button.classList.toggle("is-following", following);
    button.setAttribute("aria-pressed", String(following));
    button.setAttribute("aria-label", `${following ? "Unfollow" : "Follow"} ${target.displayName ?? "this player"}`);
    idle.textContent = following ? "Following" : "Follow";
    hover.textContent = following ? "Unfollow" : "";
  }

  button.addEventListener("click", async () => {
    if (!viewerId) {
      location.href = loginUrl();
      return;
    }
    if (button.disabled) return;
    button.disabled = true;
    try {
      const result = await setFollowing(target.id, !following);
      following = result.following;
      paint();
      onChange?.(following, result.followerCount);
    } catch (error) {
      button.title = error.message;
      console.error("Could not update follow:", error);
    } finally {
      button.disabled = false;
    }
  });
  paint();
  return button;
}
