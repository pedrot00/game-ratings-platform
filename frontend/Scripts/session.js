// Quem esta logado (GET /api/me) e o cabecalho que depende disso.
// Substitui o antigo DEMO_USER_ID: sem sessao, o usuario e um visitante (null).
import { api } from "./api.js";

let current = null;

export function loadCurrentUser() {
  current ??= api("/me")
    .then(data => data.user)
    .catch(error => {
      if (error.status === 401) return null;
      console.error("Could not load the current user:", error);
      return null;
    });
  return current;
}

// Endereco da tela de login que volta para a pagina atual depois de entrar.
export function loginUrl(mode = "login") {
  const here = `${location.pathname.split("/").pop()}${location.search}`;
  return `authPage.html?mode=${mode}&next=${encodeURIComponent(here)}`;
}

export async function logout() {
  try {
    await api("/auth/logout", { method: "POST" });
  } finally {
    location.href = "mainPage.html";
  }
}

// Cabecalho: visitante ve "Register | Log In" (o que ja esta no HTML);
// logado ve "Nome | Log Out".
function renderHeader(user) {
  const links = document.querySelector(".site-header .auth-links");
  if (!links || !user) return;

  const profile = document.createElement("a");
  profile.className = "header-profile-link";
  profile.href = "profilePage.html";
  profile.textContent = user.displayName;
  if (location.pathname.endsWith("profilePage.html") && !new URLSearchParams(location.search).get("user")) {
    profile.setAttribute("aria-current", "page");
  }

  const divider = document.createElement("span");
  divider.className = "divider";
  divider.setAttribute("aria-hidden", "true");
  divider.textContent = "|";

  const out = document.createElement("a");
  out.href = "#";
  out.textContent = "Log Out";
  out.addEventListener("click", event => {
    event.preventDefault();
    logout();
  });

  links.replaceChildren(profile, divider, out);
}

loadCurrentUser().then(user => {
  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", () => renderHeader(user));
  } else {
    renderHeader(user);
  }
});
