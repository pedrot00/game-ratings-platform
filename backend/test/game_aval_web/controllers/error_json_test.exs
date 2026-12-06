defmodule GameAvalWeb.ErrorJSONTest do
  # Formato de erro do contrato (docs/api.md): %{error: %{code, message}}
  use GameAvalWeb.ConnCase, async: true

  test "renders 404" do
    assert GameAvalWeb.ErrorJSON.render("404.json", %{}) ==
             %{error: %{code: "not_found", message: "Not found."}}
  end

  test "renders 500" do
    assert GameAvalWeb.ErrorJSON.render("500.json", %{}) ==
             %{error: %{code: "internal_error", message: "Internal Server Error"}}
  end
end
