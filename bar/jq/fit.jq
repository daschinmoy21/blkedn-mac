# How wide text is, in letters. Chinese, Japanese and Korean ones count as two.
def columns: [explode[] | if . >= 11904 then 2 else 1 end] | add // 0;

# Cuts text to n columns.
def fit($n): reduce explode[] as $c ({w: 0, s: []};
    .w += ([$c] | implode | columns) | if .w <= $n then .s += [$c] else . end)
  | (.s | implode) + (if .w > $n then "…" else "" end);
