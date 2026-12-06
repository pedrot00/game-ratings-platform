// Ajudante de DOM compartilhado pelas páginas e componentes.
// make("p", "review-body", texto) cria o elemento, põe a classe e o texto.
// O texto entra por textContent (nunca como HTML), então conteúdo vindo da API não vira código.
export function make(tag, className = "", content = "") {
  const element = document.createElement(tag);
  if (className) element.className = className;
  element.textContent = content;
  return element;
}
