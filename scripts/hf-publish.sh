#!/bin/bash
# Publish the download tree to Hugging Face (free hosting behind data.pocketbothy.com; the Cloudflare
# Worker in infra/data-redirect.js redirects there).
#
#   scripts/hf-publish.sh SRC [STAGE]
#
# SRC has the bucket layout: SRC/v1/{api,download}/..., SRC/app/*.apk (symlinks are followed).
# HF allows ~10k files per folder and ~100k per repo, so the book shelf (54k EPUBs + 54k covers) is split
# into folders of 1000 by id and into its own repos:
#   penpapertech/bothy-data          everything except the books below, same paths as SRC
#   penpapertech/bothy-books-epub    v1/download/books/{epub,epub-images}/<id/1000>/<id>.epub
#   penpapertech/bothy-books-covers  v1/download/books/covers/<id/1000>/<id>.jpg
# Upload is resumable: rerun the same command after an interruption. Catalog (v1/api) goes last.
set -euo pipefail
SRC=$(realpath "$1")
STAGE=${2:-$HOME/sp-scratch/hf-stage}
set -a; . ~/.config/bothy-hf.env; set +a
export HF_XET_FIXED_UPLOAD_CONCURRENCY=4   # 8 workers / default concurrency timed out and hung (2026-12-09)
B=v1/download/books
echo "start $(date -Is)"

# Stage as hard links (same filesystem) or copies of the link targets: no symlinks, no extra space when SRC is real files.
stage() { # stage <dest> <rsync args...>
  mkdir -p "$1"; local d=$1; shift
  rsync -a --copy-links --link-dest="$SRC" "$@" "$SRC/" "$d/"
}
shard() { # shard <dir>: <dir>/<id>.<ext> -> <dir>/<id/1000>/<id>.<ext>
  [ -d "$1" ] || return 0
  find "$1" -maxdepth 1 -type f -name '[0-9]*.*' -printf '%f\n' | while read -r f; do
    n=$(( ${f%%.*} / 1000 )); mkdir -p "$1/$n"; mv -f "$1/$f" "$1/$n/$f"
  done
}

stage "$STAGE/data" --exclude "/$B/epub/" --exclude "/$B/epub-images/" --exclude "/$B/covers/"
stage "$STAGE/epub" --include '/v1/' --include '/v1/download/' --include "/$B/" --include "/$B/epub/***" --include "/$B/epub-images/***" --exclude '*'
stage "$STAGE/covers" --include '/v1/' --include '/v1/download/' --include "/$B/" --include "/$B/covers/***" --exclude '*'
shard "$STAGE/epub/$B/epub"; shard "$STAGE/epub/$B/epub-images"; shard "$STAGE/covers/$B/covers"
echo "staged $(date -Is)"

up() { hf upload-large-folder "penpapertech/$1" "$2" --repo-type dataset --num-workers 2 --no-bars "${@:3}"; }
up bothy-books-covers "$STAGE/covers"
up bothy-books-epub "$STAGE/epub"
up bothy-data "$STAGE/data" --exclude 'v1/api/*'   # files first,
up bothy-data "$STAGE/data"                        # then the catalog
echo DONE "$(date -Is)"
