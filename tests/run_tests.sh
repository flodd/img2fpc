#!/bin/sh
# Compares img2fpc output with the grit_fpc golden files (Time-stamp line excluded).
cd "$(dirname "$0")/cases" || exit 1
BIN="$(cd ../.. && pwd)/bin/img2fpc"
ok=0; fail=0
for d in */; do
  d=${d%/}
  ( cd "$d" || exit 1
    img=$(ls *.png *.bmp 2>/dev/null | head -n 1)
    base=${img%.*}
    rm -rf out && mkdir out
    grit=$(ls *.grit | head -n 1)
    "$BIN" "$img" -fp -fts -ff "$grit" -o"out/$img" || exit 1
    for ext in s inc; do
      grep -v Time-stamp "golden/$base.$ext" > out/.g
      grep -v Time-stamp "out/$base.$ext" > out/.o
      cmp -s out/.g out/.o || exit 1
    done
    rm -f out/.g out/.o )
  if [ $? -eq 0 ]; then ok=$((ok+1)); else fail=$((fail+1)); echo "DIFF: $d"; fi
done
echo "PASSED: $ok  FAILED: $fail"
[ $fail -eq 0 ]
