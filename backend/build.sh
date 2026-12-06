#!/usr/bin/env bash
# Build de produção no Render (Build Command: ./build.sh, Root Directory: backend).
# Baseado no slide 63 da Unidade 4.1, com duas diferenças:
#   - sem `mix assets.deploy`: o projeto não usa esbuild/tailwind (o frontend é HTML/CSS/JS puro);
#   - sem `mix ecto.migrate`: migrations e seeds rodam quando o site liga (rel/overlays/bin/server),
#     porque o build do Render não tem acesso garantido ao banco.
set -o errexit

mix deps.get --only prod

# O frontend fica fora de backend/. Copiamos para priv/frontend, que vai junto na release
# e é servido pelo endpoint em produção (em desenvolvimento ele lê direto de ../frontend).
rm -rf priv/frontend
mkdir -p priv/frontend
cp -R ../frontend/Pages ../frontend/Scripts ../frontend/Style ../frontend/assets priv/frontend/

MIX_ENV=prod mix compile
MIX_ENV=prod mix release --overwrite
