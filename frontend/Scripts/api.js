// Unico ponto de contato com a API do Phoenix (docs/api.md).
// - Mesma origem: o cookie de sessao vai automaticamente.
// - Escritas levam o header X-Requested-With (protecao CSRF; sem ele o servidor responde 403).
// - Erros {error: {code, message, fields}} viram um Error com a mensagem pronta para a tela.
export async function api(path, { method = "GET", body } = {}) {
  const headers = { Accept: "application/json" };
  if (method !== "GET") headers["X-Requested-With"] = "fetch";
  if (body !== undefined) headers["Content-Type"] = "application/json";

  let response;
  try {
    response = await fetch(`/api${path}`, {
      method,
      headers,
      credentials: "same-origin",
      body: body === undefined ? undefined : JSON.stringify(body)
    });
  } catch {
    throw new Error("Could not reach the server. Check your connection and try again.");
  }

  if (response.status === 204) return null;
  const data = await response.json().catch(() => null);
  if (!response.ok) {
    const error = new Error(data?.error?.message || `Request failed (${response.status}).`);
    error.status = response.status;
    error.code = data?.error?.code;
    error.fields = data?.error?.fields;
    throw error;
  }
  return data;
}

// Busca TODAS as paginas de uma lista paginada (a API devolve no maximo 100 por vez).
// fetchAll("/reviews", "reviews", { gameId: "rdr2" }) -> { reviews: [...todas], total }
export async function fetchAll(path, key, params = {}) {
  const items = [];
  let total = 0;
  do {
    const page = await api(`${path}${query({ ...params, limit: 100, offset: items.length })}`);
    items.push(...page[key]);
    total = page.total;
    if (page[key].length === 0) break;
  } while (items.length < total);
  return { [key]: items, total };
}

// Monta a query string ignorando valores vazios: query({ gameId: "rdr2", limit: 6 }) -> "?gameId=rdr2&limit=6"
export function query(params = {}) {
  const search = new URLSearchParams();
  for (const [key, value] of Object.entries(params)) {
    if (value !== undefined && value !== null && value !== "") search.set(key, String(value));
  }
  const text = search.toString();
  return text ? `?${text}` : "";
}
