defmodule GameAvalWeb.ApiTest do
  @moduledoc """
  Testes da API (docs/api.md). Cada teste roda num banco vazio (sandbox), então criamos
  os jogos e usuários de que ele precisa. Rode com `mix test`.
  """
  use GameAvalWeb.ConnCase, async: true

  alias GameAval.Repo
  alias GameAval.Catalog.Game

  @password "senha12345"
  @body "A long enough review body to pass the twenty character minimum."

  setup do
    Repo.insert!(%Game{id: "rdr2", title: "Red Dead Redemption 2", image: "red-dead-redemption-2.jpg"})
    Repo.insert!(%Game{id: "elden", title: "Elden Ring", image: "elden-ring.jpg"})
    :ok
  end

  # ------------------------------------------------------------ ajudantes

  # Requisição como o frontend faz: JSON + cabeçalho anti-CSRF nas escritas.
  defp api(conn, method, path, body \\ nil) do
    conn =
      conn
      |> put_req_header("accept", "application/json")
      |> put_req_header("x-requested-with", "fetch")

    case body do
      nil -> dispatch(conn, @endpoint, method, path)
      body -> conn |> put_req_header("content-type", "application/json") |> dispatch(@endpoint, method, path, Jason.encode!(body))
    end
  end

  # Cadastra um usuário e devolve {conn com a sessão aberta, id do usuário}.
  defp register(username) do
    conn =
      api(build_conn(), :post, "/api/auth/register", %{
        displayName: String.capitalize(username),
        username: username,
        email: "#{username}@example.com",
        password: @password
      })

    %{"user" => %{"id" => id}} = json_response(conn, 201)
    {recycle(conn), id}
  end

  defp review(conn, game_id, rating) do
    api(conn, :put, "/api/games/#{game_id}/review", %{rating: rating, title: "My review", body: @body})
  end

  # ------------------------------------------------------------ jogos

  describe "jogos" do
    test "lista e detalhe são públicos", %{conn: conn} do
      assert %{"games" => games} = json_response(api(conn, :get, "/api/games"), 200)
      assert games |> Enum.map(& &1["id"]) |> Enum.sort() == ["elden", "rdr2"]

      assert %{"game" => %{"id" => "rdr2", "ratingCount" => 0}} =
               json_response(api(build_conn(), :get, "/api/games/rdr2"), 200)
    end

    test "jogo inexistente: 404", %{conn: conn} do
      assert %{"error" => %{"code" => "not_found", "message" => "Game not found."}} =
               json_response(api(conn, :get, "/api/games/nao-existe"), 404)
    end
  end

  # ------------------------------------------------------------ autenticação

  describe "autenticação" do
    test "cadastro abre a sessão e /api/me devolve o usuário" do
      {conn, id} = register("ana_test")

      assert %{"user" => %{"id" => ^id, "username" => "ana_test", "email" => "ana_test@example.com"}} =
               json_response(api(conn, :get, "/api/me"), 200)
    end

    test "campo com tipo errado (número no lugar de texto) usa a mensagem do campo", %{conn: conn} do
      conn =
        api(conn, :post, "/api/auth/register", %{
          displayName: 123,
          username: "tipo_errado",
          email: "tipo@example.com",
          password: 12_345_678
        })

      assert %{"error" => %{"fields" => fields}} = json_response(conn, 422)
      assert fields["displayName"] == "Display name must be 2–60 characters."
      assert fields["password"] == "Password must be at least 8 characters."
    end

    test "cadastro inválido: 422 com os campos", %{conn: conn} do
      conn = api(conn, :post, "/api/auth/register", %{displayName: "", username: "a b", email: "x", password: "123"})

      assert %{"error" => %{"code" => "validation_failed", "fields" => fields}} = json_response(conn, 422)
      assert fields |> Map.keys() |> Enum.sort() == ["displayName", "email", "password", "username"]
    end

    test "e-mail repetido: 422" do
      register("bia_test")

      conn =
        api(build_conn(), :post, "/api/auth/register", %{
          displayName: "Outra",
          username: "outra_bia",
          email: "bia_test@example.com",
          password: @password
        })

      assert %{"error" => %{"fields" => %{"email" => "Email is already registered."}}} = json_response(conn, 422)
    end

    test "login com senha errada: 401; com a certa: 200" do
      register("caio_test")

      wrong = api(build_conn(), :post, "/api/auth/login", %{email: "caio_test@example.com", password: "errada123"})
      assert %{"error" => %{"code" => "invalid_credentials"}} = json_response(wrong, 401)

      right = api(build_conn(), :post, "/api/auth/login", %{email: " CAIO_TEST@example.com ", password: @password})
      assert %{"user" => %{"username" => "caio_test"}} = json_response(right, 200)
    end

    test "logout encerra a sessão" do
      {conn, _id} = register("davi_test")
      conn = api(conn, :post, "/api/auth/logout")
      assert response(conn, 204)

      assert %{"error" => %{"code" => "unauthenticated"}} = json_response(api(recycle(conn), :get, "/api/me"), 401)
    end

    test "/api/me sem sessão: 401", %{conn: conn} do
      assert %{"error" => %{"code" => "unauthenticated", "message" => "You need to log in."}} =
               json_response(api(conn, :get, "/api/me"), 401)
    end

    test "escrita sem X-Requested-With: 403 (proteção CSRF)", %{conn: conn} do
      conn =
        conn
        |> put_req_header("content-type", "application/json")
        |> post("/api/auth/login", Jason.encode!(%{email: "x@example.com", password: @password}))

      assert %{"error" => %{"code" => "forbidden"}} = json_response(conn, 403)
    end
  end

  # ------------------------------------------------------------ reviews

  describe "reviews" do
    test "criar, editar e recalcular a média do jogo" do
      {ana, ana_id} = register("ana_rev")
      {bia, _} = register("bia_rev")

      assert %{"review" => %{"id" => review_id, "userId" => ^ana_id}, "game" => %{"ratingAverage" => 5.0}} =
               json_response(review(ana, "rdr2", 5), 200)

      assert %{"game" => %{"ratingAverage" => 4.0, "ratingCount" => 2}} = json_response(review(bia, "rdr2", 3), 200)

      # Mandar de novo edita a mesma review (uma por pessoa por jogo).
      assert %{"review" => %{"id" => ^review_id, "rating" => 1}, "game" => %{"ratingAverage" => 2.0}} =
               json_response(review(recycle(ana), "rdr2", 1), 200)

      assert %{"total" => 2} = json_response(api(build_conn(), :get, "/api/reviews?gameId=rdr2"), 200)
    end

    test "review inválida: 422 com as mensagens" do
      {conn, _} = register("eva_rev")
      conn = api(conn, :put, "/api/games/rdr2/review", %{rating: 6, title: "ab", body: "short"})

      assert %{"error" => %{"fields" => fields}} = json_response(conn, 422)

      assert fields == %{
               "rating" => "Choose a rating from 1 to 5.",
               "title" => "Title must be 3–90 characters.",
               "body" => "Review must be 20–2500 characters."
             }
    end

    test "review sem login: 401", %{conn: conn} do
      assert json_response(review(conn, "rdr2", 4), 401)
    end

    test "scope=following sem login: 401", %{conn: conn} do
      assert %{"error" => %{"code" => "unauthenticated"}} =
               json_response(api(conn, :get, "/api/reviews?scope=following"), 401)
    end

    test "parâmetro inválido: 400", %{conn: conn} do
      assert %{"error" => %{"code" => "bad_request"}} = json_response(api(conn, :get, "/api/reviews?limit=abc"), 400)
    end

    test "offset gigante: 400 (antes derrubava a consulta com 500)", %{conn: conn} do
      conn = api(conn, :get, "/api/reviews?offset=99999999999999999999")
      assert %{"error" => %{"code" => "bad_request", "message" => "Invalid offset."}} = json_response(conn, 400)
    end

    test "apagar a própria review: some da lista, a média volta e as curtidas vão junto" do
      {ana, _} = register("ana_del")
      {bia, _} = register("bia_del")
      %{"review" => %{"id" => review_id}} = json_response(review(ana, "rdr2", 5), 200)
      json_response(review(bia, "rdr2", 3), 200)
      json_response(api(recycle(bia), :put, "/api/reviews/#{review_id}/like"), 200)

      assert %{"game" => %{"id" => "rdr2", "ratingAverage" => 3.0, "ratingCount" => 1}} =
               json_response(api(recycle(ana), :delete, "/api/games/rdr2/review"), 200)

      assert %{"total" => 1} = json_response(api(build_conn(), :get, "/api/reviews?gameId=rdr2"), 200)
      assert %{"likes" => 0} = json_response(api(build_conn(), :get, "/api/community/stats"), 200)

      # De novo: não há mais review para apagar.
      assert %{"error" => %{"message" => "Review not found."}} =
               json_response(api(recycle(ana), :delete, "/api/games/rdr2/review"), 404)
    end

    test "apagar review: jogo inexistente 404 e sem login 401" do
      {ana, _} = register("cid_del")

      assert %{"error" => %{"message" => "Game not found."}} =
               json_response(api(ana, :delete, "/api/games/nao-existe/review"), 404)

      assert json_response(api(build_conn(), :delete, "/api/games/rdr2/review"), 401)
    end
  end

  # ------------------------------------------------------------ curtidas e seguir

  describe "curtidas" do
    test "curtir e descurtir a review de outra pessoa" do
      {ana, _} = register("ana_like")
      {bia, _} = register("bia_like")
      %{"review" => %{"id" => review_id}} = json_response(review(ana, "elden", 4), 200)

      assert %{"liked" => true, "likeCount" => 1} =
               json_response(api(bia, :put, "/api/reviews/#{review_id}/like"), 200)

      assert %{"liked" => false, "likeCount" => 0} =
               json_response(api(recycle(bia), :delete, "/api/reviews/#{review_id}/like"), 200)
    end

    test "não pode curtir a própria review: 422" do
      {ana, _} = register("cid_like")
      %{"review" => %{"id" => review_id}} = json_response(review(ana, "elden", 4), 200)

      assert %{"error" => %{"message" => "You can't like your own review."}} =
               json_response(api(recycle(ana), :put, "/api/reviews/#{review_id}/like"), 422)
    end
  end

  describe "seguir" do
    test "seguir e deixar de seguir" do
      {ana, _} = register("ana_follow")
      {_bia, bia_id} = register("bia_follow")

      assert %{"following" => true, "followerCount" => 1} =
               json_response(api(ana, :put, "/api/users/#{bia_id}/follow"), 200)

      assert %{"user" => %{"followedByMe" => true}} =
               json_response(api(recycle(ana), :get, "/api/users/#{bia_id}"), 200)

      assert %{"following" => false, "followerCount" => 0} =
               json_response(api(recycle(ana), :delete, "/api/users/#{bia_id}/follow"), 200)
    end

    test "não pode seguir a si mesmo: 422" do
      {ana, ana_id} = register("eli_follow")

      assert %{"error" => %{"message" => "You can't follow yourself."}} =
               json_response(api(ana, :put, "/api/users/#{ana_id}/follow"), 422)
    end
  end

  # ------------------------------------------------------------ comunidade

  describe "comunidade" do
    test "estatísticas contam membros, reviews e curtidas" do
      {ana, _} = register("ana_comm")
      {bia, _} = register("bia_comm")
      %{"review" => %{"id" => review_id}} = json_response(review(ana, "rdr2", 4), 200)
      json_response(api(bia, :put, "/api/reviews/#{review_id}/like"), 200)

      assert %{"members" => 2, "reviews" => 1, "likes" => 1, "averageRating" => 4.0} =
               json_response(api(build_conn(), :get, "/api/community/stats"), 200)
    end
  end

  # ------------------------------------------------------------ dados de demonstração (seeds)

  describe "seeds de demonstração" do
    test "carregam os dados com datas recentes (filtros semana/mês têm resultados)" do
      Repo.delete_all(Game)
      ExUnit.CaptureIO.capture_io(fn -> GameAval.Seeds.run(demo: true) end)

      assert %{"members" => 5, "reviews" => 20, "likes" => 46} =
               json_response(api(build_conn(), :get, "/api/community/stats"), 200)

      for period <- ["week", "month"] do
        assert %{"items" => [_ | _]} =
                 json_response(api(build_conn(), :get, "/api/community/most-liked?period=#{period}"), 200)
      end

      # Rodar de novo não duplica nada.
      ExUnit.CaptureIO.capture_io(fn -> GameAval.Seeds.run(demo: true) end)
      assert %{"games" => games} = json_response(api(build_conn(), :get, "/api/games"), 200)
      assert length(games) == 14
      assert %{"members" => 5} = json_response(api(build_conn(), :get, "/api/community/stats"), 200)
    end
  end

  # ------------------------------------------------------------ páginas e cabeçalhos

  describe "páginas e cabeçalhos" do
    test "página que não existe mostra a página 404 do site (HTML)", %{conn: conn} do
      conn = get(conn, "/Pages/nada.html")
      assert html_response(conn, 404) =~ "Page not found"
    end

    test "rota /api que não existe continua respondendo JSON", %{conn: conn} do
      assert %{"error" => %{"code" => "not_found"}} = json_response(get(conn, "/api/nada"), 404)
    end

    test "respostas trazem os cabeçalhos de segurança", %{conn: conn} do
      conn = get(conn, "/api/games")
      # frame-ancestors 'self': outro site não pode exibir o GameAval.io num <iframe>.
      assert [csp] = get_resp_header(conn, "content-security-policy")
      assert csp =~ "frame-ancestors 'self'"
      assert get_resp_header(conn, "x-content-type-options") == ["nosniff"]
    end

    test "cliente que não aceita JSON: 406 com code not_acceptable", %{conn: conn} do
      # Nos testes o Phoenix lança o erro; assert_error_sent confere a resposta que iria ao cliente.
      {406, _headers, body} =
        assert_error_sent(406, fn -> conn |> put_req_header("accept", "text/html") |> get("/api/games") end)

      assert %{"error" => %{"code" => "not_acceptable"}} = Jason.decode!(body)
    end
  end
end
