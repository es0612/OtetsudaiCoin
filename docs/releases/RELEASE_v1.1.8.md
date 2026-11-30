# v1.1.8 リリース手順書

ステータス: **in-progress** (手順書の下書き。ASC の操作は未着手)

このドキュメントは v1.1.8 を App Store Connect (ASC) へ提出するための手順書です。ASC への入力は `asc-submission-prep` skill (Chrome 経路) で行い、「審査へ提出」は人が押すか、人のチャットでの依頼を受けて Claude が押します。

## 0. 前提条件

- ASC で公開中: **1.1.7** (2026-11-24 公開)。2026-11-30 に `scripts/release-status.sh` (iTunes Lookup API、JP / US) で実測。前回公開から 6 日
- 基準タグ: `v1.1.7` (最新タグと一致。GitHub Release もあり)
- Marketing Version: **1.1.8** (承認済み 1.1.7 の train を閉じるため #335 で bump 済み。pbxproj 6 箇所)
- Build Number: pbxproj は **154** (Xcode Cloud の採番の下限)。提出するのは **build {未定}** (Xcode Cloud。下の「利用者に見える最後の変更」以降の commit から。TestFlight の一覧は未確認)
- ASC Age Rating で「広告」=「はい」(#86、AdMob 統合済みのため必須)
- 今回のテーマ: **午前中に付けた今日のお手伝いが、すぐ履歴と並べ替えに反映される** (#333・#339)。v1.1.7 の振り返りで決めた「利用者に見えるテーマが 1 つ merge されたら、その版を出す」(`.kiro/steering/issue-triage-rules.md`) の最初の版。Core Data のモデルは変わらない
- #332 (支払いリマインドの月ずれ) も入れる。「1.1.8 を待たせない。提出の時点で merge 済みなら同じ版に入れる」(2026-12-01 の triage で決定) のとおり、提出前の 2026-12-01 に #343 で merge した。実際の通知は月初にしか確かめられないので #332 は validating (1.1.8 の配信後の最初の 1 日に確かめる)

> 着手前に公開中の version を実測する (CLAUDE.md「公開中の version を実測」ルール):
>
> ```bash
> /bin/bash scripts/release-status.sh
> ```

### 1.1.7 (build 153 = `9ccacb4`) からの変更

利用者に見える変更だけを並べる (docs / CI / テストだけの PR は除く)。

| PR | issue | 内容 |
| --- | --- | --- |
| #337 | #333 | 午前中に付けた今日のお手伝いが、昼の 12 時まで履歴に出なかったのを直す (4 つの期間とも) |
| #341 | #339 | タスク管理の「よく使う順に並べ替え」で、午前中に付けた今日の記録も回数に入れる |
| #343 | #332 | 月初の支払いリマインドに、終わったばかりの月の未払いを入れる (額は出さない)。1 日の通知時刻より前に開いたときは当日に予約し、支払い・記録・子どもの変更のたびに予約し直す (払った月の通知が残らない) |

内部の変更 (利用者には見えない): #336 (#323 使われていない支払い処理の削除)、#338 (#306 公開中の version の定期チェック)、#335 (bump)。

利用者に見える最後の変更は #343 (merge commit `636641d`)。提出するビルドは、この commit 以降のものにする。

## 1. App Store Connect での作業 (`asc-submission-prep`)

| 手順 | 担当 | 備考 |
| --- | --- | --- |
| dry-run で差分表を作る | Claude | 書き込み 0 件 |
| 差分表の一括 OK | 人 | 表に無い書き込みはしない |
| バージョン `1.1.8` の作成 | Claude (OK 後) | 作成したバージョンは消せない |
| What's New (ja / en) の入力 | Claude (OK 後) | § 2 の文面 |
| ビルドの紐付け | Claude (OK 後) | バージョン 1.1.8・build {未定} |
| App Privacy・輸出コンプライアンス・年齢制限の確認 | **人** | 申告なので Claude は回答しない |
| **§ 3 の空欄が 0 件であることを確かめる** | Claude | 下のコマンドが `ok: ... (§ 3 の空欄 0 件 ...)` と出す。`warn:` で空欄が出たら「審査へ提出」に進まず、その項目を人に見せる (#290) |
| 「審査用に追加」→「審査へ提出」 | **人** (チャットでの依頼があれば Claude) | |

提出前の空欄チェック (`### 提出` より前の § 3 で、未チェックの項目と空の証拠欄を、ファイルの行番号つきで出す):

```bash
/bin/bash scripts/release-doc-check.sh docs/releases/RELEASE_v1.1.8.md
```

同じ script を CI (`release-doc-check.yml`) が手順書を変える PR で流す。「### 提出」が `[x]` なのに空欄がある PR は失敗する (#306)。ただし CI が止められるのは提出を**記録する** PR で、提出そのものではない。提出の前に止めるのは、上の表のこの手順。

### 1.1 スクリーンショット

変更しない。#337・#341 は見た目を変えない (各 PR 本文「見た目の変更はない」)。

### 1.2 変更しない項目

アプリ名・サブタイトル・説明文・キーワード・プロモーションテキスト・サポート URL・価格・配信地域・スクリーンショット。

> 新バージョンを作るとプロモーションテキストが ja / en とも空になることがある (v1.1.5・v1.1.6 で発生)。dry-run で空なら前の版の値を入れ直す。

### 1.3 dry-run の結果 (未実施、書き込み 0 件)

| 項目 | ロケール | ASC 現在値 | リポ値 | 分類 | 入力元 |
| --- | --- | --- | --- | --- | --- |
| バージョン | - | | 1.1.8 | create-version | pbxproj `MARKETING_VERSION` |
| ビルド | - | | build {未定} | update | TestFlight / Xcode Cloud |
| What's New | ja / en | | § 2.1 / § 2.3 | update | この手順書 |
| 審査ノート | - | | § 2.2 | update | この手順書 |
| プロモーションテキスト | ja / en | | 前の版の値 | 空なら update | 前の版の ASC 値 |
| 年齢制限「広告」 | - | | はい | バージョン作成後に再確認 | #86 |

## 2. 文言ドラフト

### 2.1 このバージョンの新機能 (What's New) — ja

> 対象は 1.1.7 (公開中) → 1.1.8 の差分。
>
> ⚠️ **ja でも絵文字は使えない** (2026-09-27 実測)。見出しは【】で表す。

```text
バージョン 1.1.8 では、朝に付けたお手伝いがすぐ見られるようになりました

【改善】
・午前中に記録したその日のお手伝いが、お昼まで履歴に出なかったのを直しました
・お手伝いの管理の「よく使う順に並べ替え」で、午前中に記録したその日のお手伝いも回数に入るようにしました
・毎月 1 日の支払いリマインドで、終わったばかりの月の支払いもお知らせするようにしました。支払った後は、その月のお知らせが届かないようにしました

引き続きおてつだいコインを楽しんでお使いください！
```

### 2.2 審査ノート (Review Notes)

```text
v1.1.8 の主な変更点 (公開中の v1.1.7 からの差分):
- Chores recorded in the morning now appear in the history right away (previously they appeared only after noon).
- "Sort by most used" in chore management now counts chores recorded this morning.
- The payment reminder on the 1st of each month now includes the month that just ended, and is rescheduled whenever allowance is paid or chores are recorded.

This app does not require sign-in. No children are pre-registered (default chores are); please add a child from the Home screen or the Settings tab to try recording chores.
If you would like to verify the English localization, please run the app with the system language set to English.
```

### 2.3 What's New (en)

> ⚠️ **plain text only, no emojis** (#85)。

```text
Version 1.1.8 shows chores recorded in the morning right away.

Improvements
- Chores recorded in the morning now appear in the history right away, instead of only after noon.
- "Sort by most used" in chore management now counts chores recorded earlier today.
- The payment reminder on the 1st of each month now also covers the month that just ended, and no longer reminds you about a month you have already paid.

Thank you for using Otetsudai Coin!
```

## 3. 提出前チェックリスト

> 各項目は「担当・取り方・証拠」の 3 点で書く。証拠を書いてから `- [x]` にする。v1.1.3〜v1.1.6 の 4 版で、「`release-version-bump-check.yml` が green」「ユニットテストが green」「ja / en で起動」のどれかが未チェックのまま提出された (ja / en は 4 版連続。#290)。
> 提出の直前に、§ 1 の作業表にあるコマンド (`scripts/release-doc-check.sh`) を流し、§ 3 の空欄が 0 件であることを確かめる。やらずに提出する項目は、チェックを付けずに項目の行へ `未実施: <理由>` と書く。

### コード / プロジェクト

- [ ] `MARKETING_VERSION` = `1.1.8` (公開中・基準タグより高い。pbxproj 6 箇所すべて) ← ITMS-90186 / 90062 対策
  - 担当: Claude
  - 取り方: `/bin/bash scripts/release-status.sh` と `grep -c 'MARKETING_VERSION = 1.1.8;' app/OtetsudaiCoin.xcodeproj/project.pbxproj`
  - 証拠:
- [ ] `CURRENT_PROJECT_VERSION` が TestFlight の最新ビルド以上 ← ITMS-90478 対策
  - 担当: Claude
  - 取り方: pbxproj の値と、TestFlight (ASC) の最新ビルド番号を並べる。Xcode Cloud が採番するので pbxproj は下限
  - 証拠:
- [ ] `release-version-bump-check.yml` が green
  - 担当: Claude
  - 取り方: bump PR の `gh pr checks 335` で `Verify version bump` が pass。短時間の pass は skip のことがあるので、`gh run view {run id} --log | grep -E 'HEAD :|BASE :|check passed'` で比較の行まで写す
  - 証拠:
- [ ] ビルド元の commit でユニットテストが green
  - 担当: Claude (この workflow はユニットテストを流さないので、ローカルで流す)
  - 取り方: 提出する build のビルド元 commit で `xcodebuild test ... > "$LOG" 2>&1; grep -E -A6 '\*\* TEST|Failing tests:' "$LOG"` (skill `running-xcodebuild-tests-and-date-fixtures` の形)
  - 証拠:
- [ ] ja / en 両方のロケールで起動する
  - 担当: Claude (Simulator。`ios-simulator-locale-testing` skill で `-AppleLanguages` を起動ごとに切り替える)
  - 取り方: ビルド元 commit を ja / en で起動し、各ロケールで最初に見えた画面のスクショを Read で目視する。証拠には日付・端末・commit と、各ロケールで見えた文言を書く (例「ja: ホームに『おてつだいコイン』／en: ホームに『Otetsudai Coin』」)
  - 証拠:

### App Store Connect

- [ ] `asc-submission-prep` の dry-run 差分表を確認し、一括 OK (人)
- [ ] バージョン `1.1.8` を作成、ビルドを紐付け (build {未定})
- [ ] 審査ノート (§ 2.2) を入力し、再読み込みして全文一致を確認
- [ ] プロモーションテキストが空なら前の版の値を入れ直し、再読み込みして全文一致を確認
- [ ] What's New (ja § 2.1 / en § 2.3) を入力し、再読み込みして全文一致を確認 (「無効な文字」エラーなし)
- [ ] 年齢制限: 「広告」=「はい」(人)
- [ ] App Privacy・輸出コンプライアンスを確認 (人)

### 提出

- [ ] 「審査用に追加」→「審査へ提出」({日時}、{誰が操作したか}。提出物の一覧と、再読み込み後のサイドバーの状態)

## 4. 完了後タスク

次の 2 つは **bump PR の merge → タグの push** の順で行う (v1.1.5 手順書 § 4 / PR #273)。

- [ ] **承認されたら**、次の version への bump PR を他の PR より先に merge する (Xcode Cloud の train closed 対策、#235)
- [ ] bump PR の merge 後すぐ `git tag -a v1.1.8 -m "v1.1.8" {ビルド元 commit} && git push origin v1.1.8` (承認前にタグを打たない)
- [ ] 公開後に `scripts/release-status.sh` で 1.1.8 を実測する
- [ ] GitHub Release を作成 (§ 2.1 / § 2.3)
- [ ] `release-retrospective` skill で振り返り

## 5. 振り返り (Retrospective)

(公開後に `release-retrospective` skill で記入。物差し: テーマ (#341) の merge から公開までの日数。1.1.7 のおまけは 16 日)
