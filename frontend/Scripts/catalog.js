// Catalogo de jogos (GET /api/games), carregado uma vez por pagina e guardado em memoria.
// Depois de loadGames(), getGameById continua sincrono, como era com Mocks/games.js.
import { api } from "./api.js";

let games = [];
let byId = new Map();
let loading = null;

export function loadGames() {
  loading ??= api("/games").then(data => {
    games = data.games;
    byId = new Map(games.map(game => [game.id, game]));
    return games;
  });
  return loading;
}

export function getGames() {
  return games;
}

export function getGameById(id) {
  return byId.get(id);
}

// Atualiza a media de um jogo depois que o usuario salva uma review.
export function updateGameRating({ id, ratingAverage, ratingCount }) {
  const game = byId.get(id);
  if (game) Object.assign(game, { ratingAverage, ratingCount });
}
