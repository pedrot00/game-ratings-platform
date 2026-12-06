import { loadCurrentUser, loginUrl } from "./session.js";
import { updateProfile } from "./userStore.js";

document.addEventListener("DOMContentLoaded", async () => {
  const user = await loadCurrentUser();
  if (!user) {
    location.href = loginUrl();
    return;
  }
  document.getElementById("settings-username").value = user.username;
  document.getElementById("settings-joined").value = new Intl.DateTimeFormat("en-US", {
    month: "long", day: "numeric", year: "numeric", timeZone: "UTC"
  }).format(new Date(`${user.joinedAt}T00:00:00Z`));
  document.getElementById("settings-email").value = user.email;
  document.getElementById("settings-display-name").value = user.displayName;
  document.getElementById("settings-bio").value = user.bio;
  const form = document.getElementById("settings-profile-form");
  const feedback = document.getElementById("settings-feedback");
  const submit = form.querySelector('[type="submit"]');
  form.addEventListener("submit", async event => {
    event.preventDefault();
    if (!form.reportValidity()) return;
    submit.disabled = true;
    try {
      const saved = await updateProfile({
        displayName: form.elements.namedItem("displayName").value,
        bio: form.elements.namedItem("bio").value
      });
      form.elements.namedItem("displayName").value = saved.displayName;
      form.elements.namedItem("bio").value = saved.bio;
      const headerName = document.querySelector(".site-header .header-profile-link");
      if (headerName) headerName.textContent = saved.displayName;
      feedback.textContent = "Public profile updated.";
    } catch (error) {
      feedback.textContent = error.message;
    } finally {
      feedback.hidden = false;
      submit.disabled = false;
    }
  });
});
