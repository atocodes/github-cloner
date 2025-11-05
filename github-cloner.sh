#!/usr/bin/env bash
set -euo pipefail

command -v curl > /dev/null || { echo "Error: curl is required. Install curl and try again"; exit 1; }
command -v jq > /dev/null || { echo "Error: jq is required. Install jq (e.g apt install jq) and try again"; exit 1; }
command -v git > /dev/null ||  { echo "Error: git is required. Install git and try again."; exit 1; }


# -- Read credentals (prefer environemtn variables) -- 
GITHUB_USER="${GITHUB_USER:-}"
GITHUB_TOKEN="${GITHUB_TOKEN:-}"

if [[ -z "$GITHUB_USER" ]]; then
  read -r -p "Github username: " GITHUB_USER
fi

if [[ -z "$GITHUB_TOKEN" ]]; then
  # Prompt for token without echo
  read -r -s -p "Github Personal Access Token: " GITHUB_TOKEN
  echo
fi


# --main loop: fetch pages until no repos returned --
per_page=100
page=1

while true; do
  echo "Fetching page $page..."

  # Use token-based auth header (safer chan embedding username:token in base64)
  # WE request up to $per_page repos per page
  response=$(curl -sS -H "Accept: application/vnd.github+json" \
-H "Authorization: token ${GITHUB_TOKEN}" \
"https://api.github.com/user/repos?per_page=${per_page}&page=${page}")

  # If repsonse is an object with message field, it's likely an error.
  if echo "$response" | jq -e 'if type=="object" and .message then true else false end' > /dev/null; then
    msg=$(echo "$response" | jq -r '.message // empty')
    echo "Github API error: $msg"
    exit 1
  fi

  # Extract clone URLs (array). If empty, break 
  mapfile -t clone_urls < <(echo "$response" | jq -r '.[].clone_url')

  if [[ ${#clone_urls[@]} -eq 0 ]]; then
    echo "No more reposotries found."
    break 
  fi

  for url in "${clone_urls[@]}"; do
    echo "Cloning $url"
    git clone "$url" || echo "Warning: failed to clone $url (continuning)"
  done

  page=$((page + 1))
done
  echo "Done."
