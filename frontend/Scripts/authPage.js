// Login e cadastro de verdade: POST /api/auth/login e POST /api/auth/register.
// A sessao fica num cookie HttpOnly criado pelo Phoenix; nada e guardado no navegador.
import { api } from "./api.js";
import "./session.js";

// Para onde ir depois de entrar: a pagina de onde o usuario veio (?next=), se for uma pagina do site.
function nextPage() {
  const next = new URLSearchParams(window.location.search).get("next") || "";
  return /^[A-Za-z]+Page\.html(\?[^#]*)?$/.test(next) && !next.startsWith("authPage") ? next : "mainPage.html";
}

document.addEventListener("DOMContentLoaded", () => {
  const views = {
    login: document.getElementById("auth-login-view"),
    register: document.getElementById("auth-register-view")
  };
  const modeLinks = document.querySelectorAll("[data-auth-mode], [data-auth-nav]");
  const passwordFields = document.querySelectorAll("[data-password-toggle]");
  const registerPassword = document.getElementById("register-password");
  const registerConfirmation = document.getElementById("register-confirm-password");

  function getMode() {
    const params = new URLSearchParams(window.location.search);
    return params.get("mode") === "register" ? "register" : "login";
  }

  function showMode(mode) {
    for (const [name, view] of Object.entries(views)) {
      view.hidden = name !== mode;
    }
    for (const link of modeLinks) {
      const linkMode = link.dataset.authMode || link.dataset.authNav;
      const active = linkMode === mode;
      link.classList.toggle("is-active", active);
      if (link.hasAttribute("data-auth-mode")) {
        if (active) link.setAttribute("aria-current", "page");
        else link.removeAttribute("aria-current");
      }
    }
    document.title = `${mode === "register" ? "Create Account" : "Log In"} — GameAval.io`;
  }

  document.addEventListener("click", event => {
    const link = event.target.closest("a[data-auth-mode], a[data-auth-nav]");
    if (!link || event.defaultPrevented || event.button !== 0 || event.metaKey || event.ctrlKey || event.shiftKey || event.altKey) return;
    event.preventDefault();
    const mode = link.dataset.authMode || link.dataset.authNav;
    if (mode !== getMode()) {
      const url = new URL(window.location.href);
      url.searchParams.set("mode", mode);
      history.pushState(null, "", url);
    }
    showMode(mode);
    views[mode].querySelector("h2").setAttribute("tabindex", "-1");
    views[mode].querySelector("h2").focus({ preventScroll: true });
  });

  window.addEventListener("popstate", () => showMode(getMode()));

  passwordFields.forEach(button => {
    button.addEventListener("click", () => {
      const input = document.getElementById(button.dataset.passwordToggle);
      const show = input.type === "password";
      input.type = show ? "text" : "password";
      button.textContent = show ? "Hide" : "Show";
      button.setAttribute("aria-label", `${show ? "Hide" : "Show"} password`);
      button.setAttribute("aria-pressed", String(show));
    });
  });

  // Custom validation for password confirmation. Native constraints handle other fields.
  function validateConfirmation() {
    const matches = registerConfirmation.value === registerPassword.value;
    registerConfirmation.setCustomValidity(matches ? "" : "Passwords do not match.");
  }
  registerPassword.addEventListener("input", validateConfirmation);
  registerConfirmation.addEventListener("input", validateConfirmation);

  // Envia o formulario para a API. Deu certo: o servidor ja criou a sessao, so falta redirecionar.
  // Deu errado: mostra a mensagem do servidor (ex.: "Invalid email or password.").
  function attachSubmit(formId, feedbackId, path, readBody) {
    const form = document.getElementById(formId);
    const feedback = document.getElementById(feedbackId);
    const submit = form.querySelector('[type="submit"]');
    form.addEventListener("submit", async event => {
      event.preventDefault();
      if (formId === "register-form") validateConfirmation();
      if (!form.reportValidity()) return;
      submit.disabled = true;
      feedback.textContent = "";
      try {
        await api(path, { method: "POST", body: readBody(form) });
        location.href = nextPage();
      } catch (error) {
        feedback.textContent = error.message;
        submit.disabled = false;
      }
    });
  }

  const value = (form, name) => form.elements.namedItem(name).value;
  attachSubmit("login-form", "login-feedback", "/auth/login", form => ({
    email: value(form, "email"),
    password: value(form, "password")
  }));
  // confirmPassword e conferido so aqui no navegador e nao e enviado.
  attachSubmit("register-form", "register-feedback", "/auth/register", form => ({
    displayName: value(form, "displayName"),
    username: value(form, "username"),
    email: value(form, "email"),
    password: value(form, "password")
  }));
  showMode(getMode());
});
