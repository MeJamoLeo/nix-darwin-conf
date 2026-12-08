# Usage: comment-rule.sh <repo-root> <baseline>
# Counts dated comments and commented-out Nix per .nix file and requires each count to match the
# baseline ("<count> <path>", absent means 0), so the backlog can only shrink.
set -euo pipefail

root=$1
baseline=$2

date_re='(^|[[:space:]])#.*20[0-9]{2}-[0-9]{2}-[0-9]{2}'
code_re='^[[:space:]]*#[[:space:]]*([A-Za-z_][A-Za-z0-9_."'\''-]*[[:space:]]*=[[:space:]].*;|\.\.?/[A-Za-z0-9_./-]+\.nix)[[:space:]]*(#.*)?$'

violations() {
  sed -E 's#https?://[^[:space:]]+##g' "$1" | grep -nE -e "$date_re" -e "$code_re" || true
}

allowed() {
  awk -v path="$1" '$2 == path { print $1; found = 1 } END { if (!found) print 0 }' "$baseline"
}

status=0
while IFS= read -r path; do
  found=$(violations "$root/$path")
  count=$(printf '%s' "$found" | grep -c '' || true)
  limit=$(allowed "$path")
  if ((count > limit)); then
    printf '%s: %s dated or commented-out lines, %s allowed (see AGENTS.md):\n%s\n' "$path" "$count" "$limit" "$found"
    status=1
  elif ((count < limit)); then
    printf '%s: backlog shrank, set its baseline to "%s %s" (drop the line at 0)\n' "$path" "$count" "$path"
    status=1
  fi
done < <(cd "$root" && find . -name '*.nix' -type f | sed 's#^\./##' | sort)

while read -r _ path; do
  if [[ ! -f "$root/$path" ]]; then
    printf '%s: listed in the baseline but missing, remove the line\n' "$path"
    status=1
  fi
done <"$baseline"

exit "$status"
