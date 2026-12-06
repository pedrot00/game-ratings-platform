// Menu do topo no celular e no tablet.
// Em telas de ate 992px o CSS esconde os links (Explore, Community, Activity, Games);
// este script cria o botao "☰" que abre e fecha esses links numa lista abaixo do cabecalho.
// Incluido em todas as paginas, antes do script da propria pagina.
import { make } from "./dom.js";

const header = document.querySelector(".site-header");
const nav = header?.querySelector(".main-nav");
const authLinks = header?.querySelector(".auth-links");

if (header && nav && authLinks) {
  nav.id ||= "site-nav";

  const button = make("button", "menu-toggle");
  button.type = "button";
  button.setAttribute("aria-controls", nav.id);
  button.append(make("span"), make("span"), make("span"));
  authLinks.after(button);

  const setOpen = open => {
    header.classList.toggle("is-menu-open", open);
    button.setAttribute("aria-expanded", String(open));
    button.setAttribute("aria-label", open ? "Close menu" : "Open menu");
  };
  setOpen(false);

  button.addEventListener("click", () => setOpen(!header.classList.contains("is-menu-open")));
  nav.addEventListener("click", event => { if (event.target.closest("a")) setOpen(false); });
  document.addEventListener("keydown", event => {
    if (event.key === "Escape" && header.classList.contains("is-menu-open")) {
      setOpen(false);
      button.focus();
    }
  });
  // Voltou para tela grande: os links aparecem normalmente, entao o menu fecha.
  window.matchMedia("(min-width: 993px)").addEventListener("change", event => {
    if (event.matches) setOpen(false);
  });
}
