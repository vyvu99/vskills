#!/bin/bash
# CANDIDATE: useQuery/useSuspenseQuery with no loading/error handling nearby
RULE_ID="frontend-usequery-no-loading-state-candidate"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.tsx$ ]] || continue
  [[ -f "$file" ]] || continue
  # Check the whole file — small components are usually <150 lines, loading state is often in the JSX below
  strip keep "$file" | grep -qE "isLoading|isPending|isError|error|isFetching|Skeleton|Spinner|Loading|ErrorState|EmptyState" && continue
  strip blank "$file" | grep -nE "\buseQuery\s*\(|\buseSuspenseQuery\s*\(" | emit "$RULE_ID" "$file"
done
