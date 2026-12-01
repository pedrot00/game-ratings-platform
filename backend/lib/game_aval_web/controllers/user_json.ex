defmodule GameAvalWeb.UserJSON do
  @moduledoc """
  Serializa usuários no formato do api.md (seção 2):
  PublicUser, Me, Person (com followedByMe) e o perfil com contagens.
  """

  # PublicUser: nunca inclui e-mail nem senha.
  def public(user) do
    %{
      id: user.id,
      username: user.username,
      displayName: user.display_name,
      bio: user.bio,
      joinedAt: user.inserted_at |> DateTime.to_date() |> Date.to_iso8601()
    }
  end

  # Me: PublicUser + email (só aparece em /api/auth/* e /api/me).
  def me(user), do: user |> public() |> Map.put(:email, user.email)

  # Person: PublicUser + followedByMe. Recebe %{user:, followed_by_me:}.
  def person(%{user: user, followed_by_me: followed_by_me}) do
    user |> public() |> Map.put(:followedByMe, followed_by_me)
  end

  # Sugestão: Person + reviewCount. Recebe %{user:, followed_by_me:, review_count:}.
  def suggested(%{review_count: review_count} = entry) do
    entry |> person() |> Map.put(:reviewCount, review_count)
  end

  # Perfil (GET /api/users/:id): PublicUser + followerCount, followingCount, followedByMe.
  def profile(%{user: user} = profile) do
    user
    |> public()
    |> Map.merge(%{
      followerCount: profile.follower_count,
      followingCount: profile.following_count,
      followedByMe: profile.followed_by_me
    })
  end
end
