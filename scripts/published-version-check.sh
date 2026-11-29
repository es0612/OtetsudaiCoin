#!/bin/bash
#
# published-version-check.sh
#
# App Store で公開中の version と、pbxproj の MARKETING_VERSION を比べる (#306 候補 #9)。
# 公開中より高くなければ失敗させ、「次のパッチへ bump する PR を先に merge する」よう知らせる。
#
# なぜ要るか: 承認済みの version のまま app/ を変える PR を merge すると、Xcode Cloud が
# ビルドを上げて ITMS-90186 / 90062 で却下される (#235)。train-open-check の
# version-bump-check.sh は「最新の v* タグ」と比べるが、タグは bump の後に打つので、
# 「公開された・タグなし・bump なし」の間は比べる相手がなく検出できない。
# 公開から bump までの遅れは 3 版続いた (1.1.6: 12 日 / 1.1.7: 5 日)。公開を知れるのは
# iTunes Lookup だけなので、それを直接見る。
#
# 環境変数 (検証用の差し替え):
#   APP_ID      : App Store の app id (デフォルト: 6747692379)
#   PBXPROJ     : 検査する pbxproj (デフォルト: app/OtetsudaiCoin.xcodeproj/project.pbxproj)
#   LOOKUP_JSON : iTunes Lookup (JP) の代わりに読む JSON ファイル
#
# 終了コード: 0 = 公開中より高い / 1 = bump が要る・pbxproj の値が揃っていない
# iTunes Lookup が取れないときは警告だけ出して 0 (一時的な失敗で失敗メールを出さないため)。
# GITHUB_ACTIONS が設定されていると ::error:: / ::warning:: の注記を出す。

set -uo pipefail

APP_ID="${APP_ID:-6747692379}"
PBXPROJ="${PBXPROJ:-app/OtetsudaiCoin.xcodeproj/project.pbxproj}"

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
source "$SCRIPT_DIR/lib/common.sh"

error() {
  if [[ -n "${GITHUB_ACTIONS:-}" ]]; then echo "::error::$1"; else echo "ERROR: $1"; fi
}
warning() {
  if [[ -n "${GITHUB_ACTIONS:-}" ]]; then echo "::warning::$1"; else echo "WARNING: $1"; fi
}

if [[ ! -f "$PBXPROJ" ]]; then
  error "pbxproj が見つかりません: ${PBXPROJ}"
  exit 1
fi

versions="$(grep -E '^[[:space:]]*MARKETING_VERSION = ' "$PBXPROJ" \
  | sed -E 's/.*MARKETING_VERSION = ([^;]+);.*/\1/' | sort -u)"
if [[ -z "$versions" ]]; then
  error "pbxproj に MARKETING_VERSION がありません: ${PBXPROJ}"
  exit 1
fi
if [[ "$(printf '%s\n' "$versions" | wc -l | tr -d ' ')" != "1" ]]; then
  error "MARKETING_VERSION がターゲット間で揃っていない: $(printf '%s' "$versions" | tr '\n' ' ')"
  exit 1
fi
marketing="$versions"

JQ="$(resolve_jq)" || {
  warning "公開中の version を確認できず (動作する jq が見つかりません)"
  exit 0
}

if [[ -n "${LOOKUP_JSON:-}" ]]; then
  json="$(cat "$LOOKUP_JSON" 2>/dev/null)"
else
  json="$(curl -s --max-time 15 "https://itunes.apple.com/lookup?id=${APP_ID}&country=jp")"
fi
published="$(printf '%s' "$json" | "$JQ" -r '.results[0].version // empty' 2>/dev/null)"

if [[ -z "$published" ]]; then
  warning "公開中の version を確認できず (iTunes Lookup が結果を返さなかった)。MARKETING_VERSION ${marketing} は比べていない"
  exit 0
fi

highest="$(printf '%s\n%s\n' "$marketing" "$published" | sort -V | tail -n 1)"
if [[ "$marketing" != "$published" && "$highest" == "$marketing" ]]; then
  echo "OK: MARKETING_VERSION ${marketing} > 公開中 ${published}"
  exit 0
fi

error "MARKETING_VERSION ${marketing} が App Store で公開中の ${published} より高くありません。次のパッチへ bump する PR を、app/ を変える PR より先に merge してください (ITMS-90186 / 90062 対策、#235)。あわせて v${published} のタグと GitHub Release を確認 (docs/releases/RELEASE_v${published}.md § 4)"
exit 1
