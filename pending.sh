#!/usr/bin/env bash
# What is done here but not on GitHub: uncommitted changes, a branch ahead of GitHub's, a release written in
# PRODUCTS.md but not tagged, a tag GitHub does not have, a release branch not at its product's tag. It asks GitHub
# itself (git ls-remote, by HTTPS: the repository is public), never this clone's origin/* refs, which go stale when
# nothing fetches. Changes nothing. Exit 0: nothing pending; 1: something is; 2: GitHub not reached.
# Run by hand, ./pending.sh, and at the start of every Claude Code session (.claude/settings.json).
set -u
cd "$(dirname "$0")" || exit 2

url=$(git remote get-url origin)
case $url in git@github.com:*) url=https://github.com/${url#git@github.com:} ;; esac
remote=$(GIT_TERMINAL_PROMPT=0 git ls-remote "$url" 2>/dev/null) || {
  echo "pending: $url not reached; nothing checked"
  exit 2
}
at() { awk -v r="$1" '$2 == r { print $1 }' <<<"$remote"; }
found=()

changes=$(git status --short)
[ -n "$changes" ] && found+=("uncommitted changes:"$'\n'"$changes")

branch=$(git symbolic-ref -q --short HEAD)
if [ -n "$branch" ]; then
  theirs=$(at "refs/heads/$branch")
  if [ -z "$theirs" ]; then
    found+=("$branch: not on GitHub")
  elif [ "$theirs" != "$(git rev-parse HEAD)" ]; then
    if git merge-base --is-ancestor "$theirs" HEAD 2>/dev/null; then
      found+=("$branch: $(git rev-list --count "$theirs"..HEAD) commit(s) not pushed")
    else
      found+=("$branch: GitHub's is at ${theirs:0:7}, ahead of this clone or apart from it (pull first)")
    fi
  fi
fi

for tag in $(git tag --list); do
  theirs=$(at "refs/tags/$tag")
  if [ -z "$theirs" ]; then
    found+=("$tag: tag not pushed")
  elif [ "$theirs" != "$(git rev-parse "refs/tags/$tag")" ]; then
    found+=("$tag: differs from GitHub's tag")
  fi
done

# each product released by tag and branch (PRODUCTS.md's Release: tag `<product>-<version>`, branch `release/<product>`)
while IFS='|' read -r _ product _ _ version release _; do
  product=$(tr -d ' `' <<<"$product")
  case $release in *"release/$product"*) ;; *) continue ;; esac
  version=$(tr -d ' ' <<<"$version")
  tag=$product-$version
  commit=$(git rev-parse -q --verify "refs/tags/$tag^{commit}") || {
    found+=("$product $version: in PRODUCTS.md, not tagged ($tag)")
    continue
  }
  [ "$(at "refs/heads/release/$product")" = "$commit" ] || found+=("release/$product: GitHub's is not at $tag, the version PRODUCTS.md names")
done < <(grep '^| `' PRODUCTS.md)

if [ ${#found[@]} -eq 0 ]; then
  echo "pending: nothing; everything here is on GitHub"
  exit 0
fi
echo "pending: done here, not on GitHub:"
printf -- '- %s\n' "${found[@]}"
exit 1
