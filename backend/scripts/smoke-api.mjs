// Teste de fumaça da API (os 22 endpoints do docs/api.md) contra o servidor rodando.
//
// Uso (em dois terminais, dentro de backend/):
//   1) mix ecto.reset        <- recria o banco com os seeds (rode ANTES de cada execução)
//      mix phx.server
//   2) node scripts/smoke-api.mjs
//
// Requer Node 18+ (fetch embutido). Outra porta/endereço: BASE_URL=http://localhost:4001 node scripts/smoke-api.mjs
// O script ALTERA dados (cria review, usuário, curtidas...), por isso o ecto.reset antes de rodar de novo.
// Os valores esperados vêm dos seeds (frontend/Mocks).

const BASE = process.env.BASE_URL ?? "http://localhost:4000";
const DEMO = { email: "demo@example.com", password: "senha12345" };
const ZERO_UUID = "00000000-0000-0000-0000-000000000000";

let passed = 0;
const failures = [];

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
// Compara objetos sem depender da ordem das chaves (a ordem em JSON não importa).
const canon = (v) =>
  Array.isArray(v) ? v.map(canon)
  : v && typeof v === "object" ? Object.fromEntries(Object.keys(v).sort().map((k) => [k, canon(v[k])]))
  : v;
const show = (value) => JSON.stringify(canon(value));

function section(title) {
  console.log(`\n== ${title}`);
}

function check(name, condition, detail = "") {
  if (condition) {
    passed += 1;
    console.log(`  [OK] ${name}`);
  } else {
    failures.push(name);
    console.log(`  [FALHOU] ${name}${detail ? `\n           ${detail}` : ""}`);
  }
}

function eq(name, actual, expected) {
  check(name, show(actual) === show(expected), `esperado ${show(expected)}\n           veio     ${show(actual)}`);
}

// Confere o formato de erro único da API: {error: {code, message}} e o status HTTP.
function err(name, res, status, code, message) {
  const e = res.json?.error;
  const actual = message === undefined ? [res.status, e?.code] : [res.status, e?.code, e?.message];
  const expected = message === undefined ? [status, code] : [status, code, message];
  eq(name, actual, expected);
}

// Cliente HTTP mínimo com "cookie jar" (uma instância = uma pessoa/navegador).
class Client {
  constructor() {
    this.cookie = null;
  }

  async req(method, path, { body, csrf = true } = {}) {
    const headers = { Accept: "application/json" };
    if (csrf && method !== "GET") headers["X-Requested-With"] = "fetch";
    if (body !== undefined) headers["Content-Type"] = "application/json";
    if (this.cookie) headers.Cookie = this.cookie;

    const res = await fetch(BASE + path, {
      method,
      headers,
      body: body === undefined ? undefined : JSON.stringify(body),
      redirect: "manual"
    });

    const setCookies =
      typeof res.headers.getSetCookie === "function"
        ? res.headers.getSetCookie()
        : [res.headers.get("set-cookie")].filter(Boolean);

    for (const line of setCookies) {
      const [pair] = line.split(";");
      const [name, ...rest] = pair.split("=");
      const value = rest.join("=");
      this.cookie = value === "" || /max-age=0/i.test(line) ? null : `${name}=${value}`;
    }

    const text = await res.text();
    let json = null;
    try {
      json = JSON.parse(text);
    } catch {
      // resposta sem JSON (204, redirect, arquivo estático)
    }
    return { status: res.status, json, text, headers: res.headers };
  }

  get(path) { return this.req("GET", path); }
  put(path, body) { return this.req("PUT", path, { body }); }
  post(path, body) { return this.req("POST", path, { body }); }
  patch(path, body) { return this.req("PATCH", path, { body }); }
  del(path) { return this.req("DELETE", path); }
}

const usernames = (res) => (res.json?.users ?? []).map((u) => u.username);
const titles = (res) => (res.json?.items ?? []).map((i) => i.review.title);

async function main() {
  const visitor = new Client();
  const demo = new Client();

  // Conexão
  try {
    await visitor.get("/");
  } catch (e) {
    console.error(`Não consegui conectar em ${BASE} (${e.cause?.code ?? e.message}).`);
    console.error("O servidor está rodando? Em outro terminal: mix phx.server");
    process.exit(2);
  }

  // ------------------------------------------------------------ raiz e estáticos
  section("Raiz e frontend estático");
  let r = await visitor.get("/");
  eq("GET / redireciona para a página inicial", [r.status, r.headers.get("location")], [302, "/Pages/mainPage.html"]);
  r = await visitor.get("/Pages/mainPage.html");
  eq("GET /Pages/mainPage.html serve o frontend", r.status, 200);

  // ------------------------------------------------------------ jogos
  section("Jogos (visitante)");
  r = await visitor.get("/api/games");
  eq("GET /api/games: 200 e 14 jogos", [r.status, r.json?.games?.length], [200, 14]);
  const rdr2 = r.json?.games?.find((g) => g.id === "rdr2");
  eq("rdr2: média 4.7 e 3 reviews (calculadas)", [rdr2?.ratingAverage, rdr2?.ratingCount], [4.7, 3]);
  eq("rdr2: caminho da imagem", rdr2?.images?.coverUrl, "../assets/images/red-dead-redemption-2.jpg");
  check("Game tem todos os campos do contrato",
    ["id", "title", "description", "developer", "publisher", "releaseDate", "genres", "platforms", "themes", "ratingAverage", "ratingCount", "images"]
      .every((k) => rdr2 && k in rdr2));
  r = await visitor.get("/api/games/rdr2");
  eq("GET /api/games/rdr2", [r.status, r.json?.game?.id], [200, "rdr2"]);
  r = await visitor.get("/api/games/nao-existe");
  err("GET /api/games/nao-existe: 404", r, 404, "not_found", "Game not found.");

  // ------------------------------------------------------------ reviews (listagem)
  section("Reviews: listagem (visitante)");
  r = await visitor.get("/api/reviews");
  const all = r.json;
  eq("GET /api/reviews: total, limit, offset", [r.status, all?.total, all?.limit, all?.offset, all?.reviews?.length], [200, 20, 50, 0, 20]);
  const created = (all?.reviews ?? []).map((x) => x.createdAt);
  check("ordem: createdAt decrescente", created.every((t, i) => i === 0 || created[i - 1] >= t));
  const first = all?.reviews?.[0];
  check("Review tem todos os campos do contrato",
    first && ["id", "gameId", "userId", "rating", "title", "body", "createdAt", "updatedAt", "author", "likeCount", "likedByMe"].every((k) => k in first)
      && ["id", "username", "displayName"].every((k) => k in first.author));
  check("datas no formato ISO com segundos", /^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/.test(first?.createdAt ?? ""));
  eq("visitante: likedByMe sempre false", (all?.reviews ?? []).some((x) => x.likedByMe), false);
  eq("likeCount de 'A world that stays with you' = 4",
    all?.reviews?.find((x) => x.title === "A world that stays with you")?.likeCount, 4);

  const uid = {};
  for (const rv of all?.reviews ?? []) uid[rv.author.username] = rv.author.id;
  eq("5 autores distintos", Object.keys(uid).sort(), ["aria_plays", "demo_player", "jonquest", "leo_checks", "mayacodes"]);

  r = await visitor.get("/api/reviews?gameId=rdr2");
  eq("filtro gameId=rdr2: 3 reviews", [r.json?.total, r.json?.reviews?.length], [3, 3]);
  r = await visitor.get(`/api/reviews?userId=${uid.aria_plays}`);
  eq("filtro userId=aria: 4 reviews", r.json?.total, 4);
  const page1 = await visitor.get("/api/reviews?limit=5&offset=0");
  const page2 = await visitor.get("/api/reviews?limit=5&offset=5");
  eq("paginação: 5 + 5, total 20, offset 5", [page1.json?.reviews?.length, page2.json?.reviews?.length, page2.json?.total, page2.json?.offset], [5, 5, 20, 5]);
  const ids1 = new Set(page1.json?.reviews?.map((x) => x.id));
  check("paginação: páginas sem repetição", page2.json?.reviews?.every((x) => !ids1.has(x.id)));
  r = await visitor.get("/api/reviews?limit=500");
  eq("limit=500 vira 100", r.json?.limit, 100);
  err("limit=abc: 400", await visitor.get("/api/reviews?limit=abc"), 400, "bad_request");
  err("offset=-1: 400", await visitor.get("/api/reviews?offset=-1"), 400, "bad_request");
  err("scope inválido: 400", await visitor.get("/api/reviews?scope=xyz"), 400, "bad_request");
  err("userId inválido: 400", await visitor.get("/api/reviews?userId=nope"), 400, "bad_request");
  err("scope=following sem login: 401", await visitor.get("/api/reviews?scope=following"), 401, "unauthenticated", "You need to log in.");

  // ------------------------------------------------------------ comunidade
  section("Comunidade (visitante)");
  r = await visitor.get("/api/community/stats");
  eq("stats", [r.status, r.json], [200, { members: 5, reviews: 20, likes: 46, averageRating: 4.6 }]);

  r = await visitor.get("/api/community/most-liked?period=all&limit=50");
  eq("most-liked: 19 reviews com ao menos 1 curtida", [r.status, r.json?.items?.length], [200, 19]);
  eq("most-liked: ordem (empate resolvido pela curtida mais recente)", titles(r).slice(0, 4), [
    "A mystery worth exploring blind", "Choices that truly matter", "A world that stays with you", "Side quests worth remembering"
  ]);
  eq("most-liked: likes e likeCount do primeiro", [r.json?.items?.[0]?.likes, r.json?.items?.[0]?.review?.likeCount], [4, 4]);
  const allIds = (r.json?.items ?? []).map((i) => i.review.id);
  r = await visitor.get("/api/community/most-liked?period=banana&limit=50");
  eq("period desconhecido vale como all", (r.json?.items ?? []).map((i) => i.review.id), allIds);
  for (const period of ["week", "month"]) {
    r = await visitor.get(`/api/community/most-liked?period=${period}`);
    check(`most-liked period=${period}: 200 e lista com itens (datas deslocadas pelos seeds)`, r.status === 200 && r.json?.items?.length > 0);
  }
  r = await visitor.get("/api/community/most-liked?limit=2");
  eq("most-liked limit=2", r.json?.items?.length, 2);

  r = await visitor.get("/api/community/top-games?limit=50");
  eq("top-games: 14 jogos", r.json?.items?.length, 14);
  eq("top-games: ordem dos 4 primeiros", (r.json?.items ?? []).slice(0, 4).map((i) => i.gameId), ["rdr2", "elden", "bg3", "cyberpunk"]);
  eq("top-games: rdr2", r.json?.items?.[0], { gameId: "rdr2", reviews: 3, likes: 9, average: 4.7 });
  eq("top-games limit=2", (await visitor.get("/api/community/top-games?limit=2")).json?.items?.length, 2);

  r = await visitor.get("/api/community/top-reviewers");
  const tr = r.json?.items ?? [];
  eq("top-reviewers: 5 pessoas", [r.status, tr.length], [200, 5]);
  eq("top-reviewers: 1º aria (15 curtidas, 4 reviews)", [tr[0]?.user?.username, tr[0]?.likes, tr[0]?.reviews], ["aria_plays", 15, 4]);
  eq("top-reviewers: 2º demo (9 curtidas)", [tr[1]?.user?.username, tr[1]?.likes], ["demo_player", 9]);
  eq("top-reviewers: 3º e 4º empatam em 8 (maya e jon)", [tr.slice(2, 4).map((i) => i.user.username).sort(), tr[2]?.likes, tr[3]?.likes], [["jonquest", "mayacodes"], 8, 8]);
  eq("top-reviewers: 5º leo (6 curtidas)", [tr[4]?.user?.username, tr[4]?.likes], ["leo_checks", 6]);
  check("top-reviewers: Person sem e-mail e com followedByMe", tr.every((i) => !("email" in i.user) && i.user.followedByMe === false));

  // ------------------------------------------------------------ usuários
  section("Usuários e seguidores (visitante)");
  r = await visitor.get(`/api/users/${uid.aria_plays}`);
  eq("perfil da Aria: contagens", [r.status, r.json?.user?.followerCount, r.json?.user?.followingCount, r.json?.user?.followedByMe], [200, 4, 2, false]);
  check("perfil não expõe e-mail", r.json?.user && !("email" in r.json.user));
  eq("perfil: joinedAt só data", r.json?.user?.joinedAt, "2025-11-08");
  err("usuário inexistente: 404", await visitor.get(`/api/users/${ZERO_UUID}`), 404, "not_found", "User not found.");
  err("id que não é UUID: 404", await visitor.get("/api/users/nope"), 404, "not_found", "User not found.");
  r = await visitor.get(`/api/users/${uid.aria_plays}/followers`);
  eq("seguidores da Aria: mais recente primeiro", [r.json?.total, usernames(r)], [4, ["jonquest", "mayacodes", "demo_player", "leo_checks"]]);
  check("visitante: followedByMe false em todos", r.json?.users?.every((u) => u.followedByMe === false));
  r = await visitor.get(`/api/users/${uid.demo_player}/following`);
  eq("quem o demo segue: mais recente primeiro", [r.json?.total, usernames(r)], [3, ["mayacodes", "leo_checks", "aria_plays"]]);
  r = await visitor.get(`/api/users/${uid.demo_player}/following?limit=2`);
  eq("following com limit=2: 2 itens, total 3", [r.json?.users?.length, r.json?.total], [2, 3]);

  // ------------------------------------------------------------ segurança sem sessão
  section("Segurança (sem sessão)");
  err("POST sem X-Requested-With: 403", await visitor.req("POST", "/api/auth/login", { body: DEMO, csrf: false }), 403, "forbidden");
  err("GET /api/me: 401", await visitor.get("/api/me"), 401, "unauthenticated", "You need to log in.");
  err("PATCH /api/me: 401", await visitor.patch("/api/me", { displayName: "X Y" }), 401, "unauthenticated");
  err("GET /api/me/suggested-users: 401", await visitor.get("/api/me/suggested-users"), 401, "unauthenticated");
  err("GET /api/me/popular-games: 401", await visitor.get("/api/me/popular-games"), 401, "unauthenticated");
  err("PUT review: 401", await visitor.put("/api/games/jedi/review", {}), 401, "unauthenticated");
  err("PUT like: 401", await visitor.put(`/api/reviews/${ZERO_UUID}/like`), 401, "unauthenticated");
  err("DELETE like: 401", await visitor.del(`/api/reviews/${ZERO_UUID}/like`), 401, "unauthenticated");
  err("PUT follow: 401", await visitor.put(`/api/users/${ZERO_UUID}/follow`), 401, "unauthenticated");
  err("DELETE follow: 401", await visitor.del(`/api/users/${ZERO_UUID}/follow`), 401, "unauthenticated");
  eq("logout sem sessão: 204 (idempotente)", (await visitor.post("/api/auth/logout")).status, 204);

  // ------------------------------------------------------------ autenticação
  section("Autenticação");
  err("login com senha errada: 401", await visitor.post("/api/auth/login", { email: DEMO.email, password: "errada123" }), 401, "invalid_credentials", "Invalid email or password.");
  err("login com e-mail desconhecido: 401 (mesma mensagem)", await visitor.post("/api/auth/login", { email: "ninguem@example.com", password: "senha12345" }), 401, "invalid_credentials", "Invalid email or password.");
  r = await demo.post("/api/auth/login", { email: "  DEMO@Example.com ", password: DEMO.password });
  eq("login do demo (e-mail com espaços/maiúsculas)", [r.status, r.json?.user?.username, r.json?.user?.email], [200, "demo_player", "demo@example.com"]);
  check("login devolve Me e abre sessão", !!demo.cookie);
  r = await demo.get("/api/me");
  eq("GET /api/me com sessão", [r.status, r.json?.user?.id, r.json?.user?.email], [200, uid.demo_player, "demo@example.com"]);
  const demoId = r.json?.user?.id;

  r = await visitor.post("/api/auth/register", { displayName: "", username: "a b", email: "x", password: "123" });
  eq("cadastro inválido: 422 com fields", [r.status, r.json?.error?.code, Object.keys(r.json?.error?.fields ?? {}).sort()], [422, "validation_failed", ["displayName", "email", "password", "username"]]);
  eq("cadastro inválido: message = primeira mensagem", r.json?.error?.message, "Display name must be 2–60 characters.");
  r = await visitor.post("/api/auth/register", { displayName: "Dup", username: "dup_user_x", email: "demo@example.com", password: "senha12345" });
  eq("e-mail repetido: 422 (índice único)", [r.status, r.json?.error?.fields?.email], [422, "Email is already registered."]);
  r = await visitor.post("/api/auth/register", { displayName: "Dup", username: "DEMO_PLAYER", email: "dup2@example.com", password: "senha12345" });
  eq("username repetido sem diferenciar maiúsculas: 422", [r.status, r.json?.error?.fields?.username], [422, "Username is already taken."]);

  const stamp = Date.now().toString(36);
  const newUser = { displayName: "Tester", username: `tester_${stamp}`, email: `Tester_${stamp}@Example.com`, password: "senha12345" };
  const newbie = new Client();
  r = await newbie.post("/api/auth/register", newUser);
  eq("cadastro válido: 201, e-mail em minúsculas", [r.status, r.json?.user?.email, r.json?.user?.bio], [201, newUser.email.toLowerCase(), ""]);
  eq("cadastro já inicia a sessão", (await newbie.get("/api/me")).json?.user?.username, newUser.username);
  eq("logout: 204", (await newbie.post("/api/auth/logout")).status, 204);
  err("depois do logout: /api/me 401", await newbie.get("/api/me"), 401, "unauthenticated");
  eq("novo usuário consegue entrar (senha confere)", (await new Client().post("/api/auth/login", { email: newUser.email, password: newUser.password })).status, 200);

  // ------------------------------------------------------------ perfil
  section("Perfil (demo)");
  r = await demo.patch("/api/me", { displayName: "  Demo Player X ", bio: " New bio ", username: "hacker", email: "h@x.com" });
  eq("PATCH /api/me: só displayName e bio mudam (com trim)", [r.status, r.json?.user?.displayName, r.json?.user?.bio, r.json?.user?.username, r.json?.user?.email], [200, "Demo Player X", "New bio", "demo_player", "demo@example.com"]);
  r = await demo.patch("/api/me", { displayName: "a" });
  eq("displayName curto: 422", [r.status, r.json?.error?.fields?.displayName], [422, "Display name must be 2–60 characters."]);
  r = await demo.patch("/api/me", { displayName: "Demo Player", bio: "x".repeat(301) });
  eq("bio longa: 422", [r.status, r.json?.error?.fields?.bio], [422, "Biography cannot exceed 300 characters."]);
  r = await demo.patch("/api/me", { displayName: "Demo Player", bio: "Exploring one game at a time." });
  eq("perfil restaurado", [r.status, r.json?.user?.displayName], [200, "Demo Player"]);

  // ------------------------------------------------------------ visão do usuário logado
  section("Visão do usuário logado (demo)");
  r = await demo.get("/api/reviews?scope=following&limit=50");
  eq("scope=following: 12 reviews (Aria, Leo, Maya)", [r.status, r.json?.total], [200, 12]);
  const followingAuthors = new Set((r.json?.reviews ?? []).map((x) => x.author.username));
  eq("scope=following: nunca as próprias nem de quem não segue", [...followingAuthors].sort(), ["aria_plays", "leo_checks", "mayacodes"]);
  eq("scope=following&limit=6", (await demo.get("/api/reviews?scope=following&limit=6")).json?.reviews?.length, 6);
  r = await demo.get("/api/reviews?limit=50");
  eq("likedByMe: o demo curtiu 6 reviews", r.json?.reviews?.filter((x) => x.likedByMe).length, 6);
  r = await demo.get(`/api/users/${uid.aria_plays}`);
  eq("perfil da Aria visto pelo demo: followedByMe", r.json?.user?.followedByMe, true);
  r = await demo.get(`/api/users/${uid.aria_plays}/followers`);
  eq("seguidores da Aria: followedByMe por pessoa",
    Object.fromEntries((r.json?.users ?? []).map((u) => [u.username, u.followedByMe])),
    { jonquest: false, mayacodes: true, demo_player: false, leo_checks: true });
  r = await demo.get("/api/me/suggested-users");
  // O usuário "tester_..." foi criado mais acima neste mesmo teste (0 reviews), então também é sugerido, depois do Jon.
  eq("suggested-users: Jon (4 reviews) e depois o usuário novo (0 reviews)",
    [usernames(r), (r.json?.users ?? []).map((u) => u.reviewCount), (r.json?.users ?? []).map((u) => u.followedByMe)],
    [["jonquest", newUser.username], [4, 0], [false, false]]);
  r = await demo.get("/api/me/popular-games");
  eq("popular-games: ordem players, média, gameId", (r.json?.items ?? []).map((i) => i.gameId), ["rdr2", "elden", "gow", "outerwilds"]);
  eq("popular-games: rdr2", r.json?.items?.[0], { gameId: "rdr2", players: 2, average: 4.5 });
  eq("popular-games limit=1", (await demo.get("/api/me/popular-games?limit=1")).json?.items?.length, 1);
  err("popular-games limit=0: 400", await demo.get("/api/me/popular-games?limit=0"), 400, "bad_request");

  // ------------------------------------------------------------ curtidas
  section("Curtidas (demo)");
  const tlou = (await demo.get("/api/reviews?gameId=tlou1")).json?.reviews?.[0];
  eq("review de The Last of Us: 3 curtidas, demo ainda não curtiu", [tlou?.likeCount, tlou?.likedByMe], [3, false]);
  eq("PUT like", (await demo.put(`/api/reviews/${tlou.id}/like`)).json, { liked: true, likeCount: 4 });
  eq("PUT like de novo é idempotente", (await demo.put(`/api/reviews/${tlou.id}/like`)).json, { liked: true, likeCount: 4 });
  r = await demo.get("/api/reviews?gameId=tlou1");
  eq("listagem reflete a curtida", [r.json?.reviews?.[0]?.likeCount, r.json?.reviews?.[0]?.likedByMe], [4, true]);
  eq("DELETE like", (await demo.del(`/api/reviews/${tlou.id}/like`)).json, { liked: false, likeCount: 3 });
  eq("DELETE like de novo é idempotente", (await demo.del(`/api/reviews/${tlou.id}/like`)).json, { liked: false, likeCount: 3 });
  const own = all.reviews.find((x) => x.gameId === "elden" && x.author.username === "demo_player");
  err("curtir a própria review: 422", await demo.put(`/api/reviews/${own.id}/like`), 422, "validation_failed", "You can't like your own review.");
  err("curtir review inexistente: 404", await demo.put(`/api/reviews/${ZERO_UUID}/like`), 404, "not_found", "Review not found.");
  err("curtir id inválido: 404", await demo.put("/api/reviews/nope/like"), 404, "not_found", "Review not found.");
  err("descurtir review inexistente: 404", await demo.del(`/api/reviews/${ZERO_UUID}/like`), 404, "not_found", "Review not found.");

  // ------------------------------------------------------------ seguir
  section("Seguir (demo)");
  eq("PUT follow no Jon", (await demo.put(`/api/users/${uid.jonquest}/follow`)).json, { following: true, followerCount: 1 });
  eq("PUT follow de novo é idempotente", (await demo.put(`/api/users/${uid.jonquest}/follow`)).json, { following: true, followerCount: 1 });
  r = await demo.get(`/api/users/${uid.jonquest}`);
  eq("perfil do Jon reflete", [r.json?.user?.followedByMe, r.json?.user?.followerCount], [true, 1]);
  eq("demo agora segue 4", (await demo.get(`/api/users/${demoId}/following`)).json?.total, 4);
  eq("DELETE follow", (await demo.del(`/api/users/${uid.jonquest}/follow`)).json, { following: false, followerCount: 0 });
  eq("DELETE follow de novo é idempotente", (await demo.del(`/api/users/${uid.jonquest}/follow`)).json, { following: false, followerCount: 0 });
  err("seguir a si mesmo: 422", await demo.put(`/api/users/${demoId}/follow`), 422, "validation_failed", "You can't follow yourself.");
  err("seguir usuário inexistente: 404", await demo.put(`/api/users/${ZERO_UUID}/follow`), 404, "not_found", "User not found.");
  err("deixar de seguir inexistente: 404", await demo.del(`/api/users/${ZERO_UUID}/follow`), 404, "not_found", "User not found.");

  // ------------------------------------------------------------ criar/editar review
  section("Criar e editar review (demo, Jedi Survivor)");
  const goodBody = "Lightsaber combat and exploration were both great, and the story held my attention throughout.";
  r = await demo.put("/api/games/jedi/review", { rating: 5, title: "Great flying and fights", body: goodBody, userId: uid.aria_plays });
  const rv = r.json?.review;
  eq("criação: 200 e autor vem da sessão (userId do corpo é ignorado)", [r.status, rv?.userId, rv?.author?.username, rv?.likeCount, rv?.likedByMe], [200, demoId, "demo_player", 0, false]);
  eq("criação: createdAt idêntico a updatedAt", rv?.createdAt, rv?.updatedAt);
  eq("criação: game traz a nova média (Leo 4 + demo 5)", r.json?.game, { id: "jedi", ratingAverage: 4.5, ratingCount: 2 });

  await sleep(1200); // as datas têm precisão de segundos
  r = await demo.put("/api/games/jedi/review", { rating: 3, title: "  Changed my mind a bit  ", body: goodBody });
  eq("edição: mesma review, título com trim", [r.status, r.json?.review?.id, r.json?.review?.title, r.json?.review?.rating], [200, rv?.id, "Changed my mind a bit", 3]);
  eq("edição: createdAt permanece", r.json?.review?.createdAt, rv?.createdAt);
  check("edição: updatedAt muda", r.json?.review?.updatedAt > rv?.createdAt, `createdAt ${rv?.createdAt}, updatedAt ${r.json?.review?.updatedAt}`);
  eq("edição: média recalculada (Leo 4 + demo 3)", r.json?.game, { id: "jedi", ratingAverage: 3.5, ratingCount: 2 });
  eq("continua só uma review do demo no jogo", (await demo.get("/api/reviews?gameId=jedi")).json?.total, 2);
  r = await visitor.get("/api/games/jedi");
  eq("GET /api/games/jedi acompanha a média", [r.json?.game?.ratingAverage, r.json?.game?.ratingCount], [3.5, 2]);

  r = await demo.put("/api/games/jedi/review", { rating: 6, title: "ab", body: "short" });
  eq("validação: 422 com as 3 mensagens", [r.status, r.json?.error?.message, r.json?.error?.fields], [
    422, "Choose a rating from 1 to 5.",
    { rating: "Choose a rating from 1 to 5.", title: "Title must be 3–90 characters.", body: "Review must be 20–2500 characters." }
  ]);
  r = await demo.put("/api/games/jedi/review", {});
  eq("corpo vazio: 422 com rating, title e body", [r.status, Object.keys(r.json?.error?.fields ?? {}).sort()], [422, ["body", "rating", "title"]]);
  err("jogo inexistente: 404", await demo.put("/api/games/nao-existe/review", { rating: 4, title: "Fine game", body: goodBody }), 404, "not_found", "Game not found.");

  r = await visitor.get("/api/community/stats");
  eq("stats depois dos testes: 21 reviews, 46 curtidas", [r.json?.reviews, r.json?.likes], [21, 46]);

  // ------------------------------------------------------------ apagar review
  section("Apagar review (demo, Jedi Survivor)");
  r = await demo.del("/api/games/jedi/review");
  eq("DELETE review: 200 e média volta a ser só a do Leo", [r.status, r.json?.game], [200, { id: "jedi", ratingAverage: 4, ratingCount: 1 }]);
  eq("review sumiu da lista do jogo", (await visitor.get("/api/reviews?gameId=jedi")).json?.total, 1);
  err("apagar de novo: 404", await demo.del("/api/games/jedi/review"), 404, "not_found", "Review not found.");
  err("apagar em jogo inexistente: 404", await demo.del("/api/games/nao-existe/review"), 404, "not_found", "Game not found.");
  err("apagar sem login: 401", await visitor.del("/api/games/rdr2/review"), 401, "unauthenticated");
  eq("stats depois de apagar: 20 reviews", (await visitor.get("/api/community/stats")).json?.reviews, 20);

  // ------------------------------------------------------------ erros e página 404
  section("Erros e página 404");
  err("offset gigante: 400 (não 500)", await visitor.get("/api/reviews?offset=99999999999999999999"), 400, "bad_request", "Invalid offset.");
  r = await visitor.get("/Pages/nao-existe.html");
  check("página inexistente: 404 com a página do site", r.status === 404 && r.text.includes("Page not found"));
  err("rota /api inexistente: 404 em JSON", await visitor.get("/api/nao-existe"), 404, "not_found");
  check("cabeçalho de segurança (frame-ancestors)", (r.headers.get("content-security-policy") ?? "").includes("frame-ancestors 'self'"));

  // ------------------------------------------------------------ resumo
  console.log(`\n${"=".repeat(50)}\n${passed} verificações OK, ${failures.length} falharam`);
  if (failures.length > 0) {
    console.log("\nFalhas:");
    for (const name of failures) console.log(`  - ${name}`);
    process.exit(1);
  }
}

main().catch((e) => {
  console.error("\nErro inesperado no script:", e);
  process.exit(2);
});
