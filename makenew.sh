#!/usr/bin/env bash

set -eu
set -o pipefail

fail () {
  echo "$1" >&2
  exit 1
}

check_env () {
  local cmd status markers file
  for cmd in git sed rm; do
    command -v "$cmd" >/dev/null || fail "Could not find '$cmd'."
  done
  [[ -d .git ]] || fail 'Run this script from the root of a fresh clone.'
  status=$(git status --porcelain --untracked-files=normal)
  [[ -z $status ]] || fail 'Commit or stash your changes first.'
  git remote get-url origin >/dev/null || fail 'Expected an origin remote.'
  git ls-files --error-unmatch makenew.sh .gitattributes README.md LICENSE.txt package.json package-lock.json >/dev/null
  markers=$(sed -En 's/^<!-- makenew:(start|end) -->[[:space:]]*$/\1/p' README.md)
  [[ $markers == $'start\nend' ]] || fail 'Expected one pair of makenew markers in README.md.'
  git ls-files -z | while IFS= read -r -d '' file; do
    [[ ! -e $file.sedbak && ! -L $file.sedbak ]] || fail "Backup already exists: $file.sedbak"
  done
  echo
  echo 'Ready to bootstrap your new project!'
  echo
}

stage_env () {
  echo
  echo 'Removing origin and tags.'
  git for-each-ref --format='delete %(refname)' refs/tags | git update-ref --stdin
  git remote rm origin
  echo
  git rm makenew.sh .gitattributes
  echo
  echo 'Staging changes.'
  git add --update
  echo
  echo 'Done!'
  echo
}

replace () {
  local file=$1
  shift
  sed -i.sedbak "$@" "./$file"
  rm "./$file.sedbak"
}

escape () {
  printf '%s\n' "$1" | sed 's/[\\&|]/\\&/g'
}

escape_string () {
  printf '%s\n' "$1" | sed 's/[\\"]/\\&/g; s/[\\&|]/\\&/g'
}

makenew () {
  echo 'Answer all prompts.'
  echo 'There are no defaults.'
  echo 'Example values are shown in parentheses.'
  read -r -p '> Package title (My Package): ' mk_title
  read -r -p '> Package name (@namespace/my-package): ' mk_slug
  read -r -p '> Short package description (Foos and bars.): ' mk_description
  read -r -p '> Author name (Linus Torvalds): ' mk_author
  read -r -p '> Author email (linus@example.com): ' mk_email
  read -r -p '> GitHub user or organization name (my-user): ' mk_user
  read -r -p '> GitHub repository name (my-repo): ' mk_repo

  [[ -n $mk_title && -n $mk_description && -n $mk_author ]] || fail 'Title, description, and author are required.'
  [[ ! $mk_title$mk_description$mk_author$mk_email =~ [[:cntrl:]] ]] || fail 'Control characters are not supported.'
  [[ $mk_slug =~ ^(@[a-z0-9][a-z0-9._-]*/)?[a-z0-9][a-z0-9._-]*$ && ${#mk_slug} -le 214 ]] || fail 'Invalid package name.'
  [[ $mk_slug != node_modules && $mk_slug != favicon.ico ]] || fail 'Invalid package name.'
  [[ $mk_email =~ ^[^[:space:]@]+@[^[:space:]@]+$ ]] || fail 'Invalid author email.'
  [[ $mk_user =~ ^[a-zA-Z0-9_-]+$ ]] || fail 'Invalid GitHub owner.'
  [[ $mk_repo =~ ^[a-zA-Z0-9_.-]+$ && $mk_repo != . && $mk_repo != .. ]] || fail 'Invalid repository name.'

  echo
  echo 'Replacing boilerplate.'
  local file
  git grep --cached -Ilz 'makenew/jsmodule' -- . ':!makenew.sh' ':!package-lock.json' |
    while IFS= read -r -d '' file; do
      replace "$file" -E \
        -e "s#github\.com([:/])makenew/jsmodule(\.git)?([^[:alnum:]_.-]|$)#github.com\1$mk_user/$mk_repo\2\3#g" \
        -e "s#@makenew/jsmodule(\.svg)?([^[:alnum:]_.-]|$)#$mk_slug\1\2#g"
    done

  replace README.md \
    -e '/^<!-- makenew:start -->[[:space:]]*$/,/^<!-- makenew:end -->[[:space:]]*$/c\
TODO
' \
    -e "s|^[$] cd jsmodule|$ cd $mk_repo|" \
    -e "s|^Package skeleton for a JavaScript module\.|$(escape "$mk_description")|" \
    -e "s|^# JavaScript Module Package Skeleton|# $(escape "$mk_title")|"
  replace LICENSE.txt -e "s|Evan Sosenko|$(escape "$mk_author")|"
  replace package.json \
    -e 's/^  "version": "[^"]*"/  "version": "0.0.0"/' \
    -e "s|^  \"description\": \"[^\"]*\"|  \"description\": \"$(escape_string "$mk_description")\"|" \
    -e "s|^    \"name\": \"Evan Sosenko\"|    \"name\": \"$(escape_string "$mk_author")\"|" \
    -e "s|^    \"email\": \"razorx@evansosenko\.com\"|    \"email\": \"$(escape_string "$mk_email")\"|"
  replace package-lock.json -E \
    -e '1,/^    }/ {' \
    -e "s|^( +)\"name\": \"@makenew/jsmodule\"|\1\"name\": \"$mk_slug\"|" \
    -e 's/^( +)"version": "[^"]*"/\1"version": "0.0.0"/' \
    -e '}'
}

check_env
makenew
stage_env
exit
