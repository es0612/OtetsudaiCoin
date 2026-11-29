#!/bin/bash
# scripts/published-version-check.sh の自己テスト (#306 候補 #9)。
# 答えの分かっている fixture で、終了コードと出力の文言を確かめる。
# CI (train-open-check.yml) とローカルの両方から、リポのルートで呼ぶ:
#   bash scripts/testdata/published-version-check/selftest.sh
#
# GITHUB_ACTIONS を外して呼ぶ (期待どおりの FAIL の ::error:: 注記を green の run に出さないため)。

set -uo pipefail

D="scripts/testdata/published-version-check"
failed=0

expect() { # 名前 pbxproj lookup 期待する終了コード 出力に含まれるべき文言
  local name="$1" pbx="$2" lookup="$3" want_code="$4" want_text="$5" out code
  out="$(env -u GITHUB_ACTIONS PBXPROJ="$D/$pbx" LOOKUP_JSON="$D/$lookup" \
    bash scripts/published-version-check.sh 2>&1)"
  code=$?
  if [[ $code -eq $want_code ]] && grep -qF -- "$want_text" <<<"$out"; then
    echo "PASS: $name"
  else
    echo "FAIL: ${name} (exit=${code}, 期待は exit ${want_code}・「${want_text}」を含む)"
    printf '%s\n' "$out" | sed 's/^/    | /'
    failed=1
  fi
}

expect "bump 済み (1.1.8 > 公開中 1.1.7)"      pbxproj-1.1.8   lookup-1.1.7.json   0 "OK"
expect "bump 忘れ (1.1.7 = 公開中 1.1.7)"      pbxproj-1.1.7   lookup-1.1.7.json   1 "次のパッチへ bump"
expect "version の比較 (1.1.9 < 公開中 1.1.10)" pbxproj-1.1.9   lookup-1.1.10.json  1 "次のパッチへ bump"
expect "lookup の結果 0 件は警告だけ"          pbxproj-1.1.8   lookup-empty.json   0 "確認できず"
expect "lookup が JSON でないときも警告だけ"   pbxproj-1.1.8   lookup-broken.json  0 "確認できず"
expect "ターゲット間で値が揃っていない"        pbxproj-mixed   lookup-1.1.7.json   1 "揃っていない"

if [[ $failed -ne 0 ]]; then
  echo "self-test: FAIL"
  exit 1
fi
echo "self-test: all passed"
