# v1.1.8 リリース手順書

ステータス: **done** (2026-12-02 15:00 に build 158 で審査へ提出し、2026-12-03 に公開 (JP / US)。振り返り § 5 は未記入)

このドキュメントは v1.1.8 を App Store Connect (ASC) へ提出するための手順書です。ASC への入力は `asc-submission-prep` skill (Chrome 経路) で行い、「審査へ提出」は人が押すか、人のチャットでの依頼を受けて Claude が押します。

## 0. 前提条件

- ASC で公開中: **1.1.7** (2026-11-24 公開)。2026-11-30 に `scripts/release-status.sh` (iTunes Lookup API、JP / US) で実測。前回公開から 6 日
- 基準タグ: `v1.1.7` (最新タグと一致。GitHub Release もあり)
- Marketing Version: **1.1.8** (承認済み 1.1.7 の train を閉じるため #335 で bump 済み。pbxproj 6 箇所)
- Build Number: pbxproj は **154** (Xcode Cloud の採番の下限)。提出するのは **build 158** (Xcode Cloud が #343 の merge commit `636641d` から Xcode 27.2 で作成。TestFlight で「提出準備完了」。2026-12-02 の triage で「build 158 で今進める」と決定し、#346 は次の版に回す)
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
| ビルドの紐付け | Claude (OK 後) | バージョン 1.1.8・build 158 |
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

### 1.3 dry-run と書き込みの結果 (2026-12-02)

dry-run (書き込み 0 件) の差分表を確認ページで出し、人が一括 OK した後に書き込んだ。

| 項目 | ロケール | dry-run 時の ASC | 書いた値 | 分類 | 書き込み後の読み戻し |
| --- | --- | --- | --- | --- | --- |
| バージョン | - | 1.1.7 のみ | 1.1.8 | create-version | サイドバー「1.1.8 提出準備中」 |
| ビルド | - | - | build 158 (1.1.8) | update | ビルド欄「158 / 1.1.8」。輸出コンプライアンスの質問は出なかった |
| What's New | ja / en | 1.1.7 の文 | § 2.1 / § 2.3 | update | 再読み込みで全文一致 (ja 238 字 / en 450 字) |
| 審査ノート | - | 1.1.7 の文 | § 2.2 | update | 再読み込みで全文一致 (677 字) |
| プロモーションテキスト | ja / en | 作成後に読む | - | unchanged | 1.1.7 の値が引き継がれていた (ja 56 字 / en 132 字、全文一致)。書き込みなし |
| 連絡先 | - | 作成後に読む | - | unchanged | 名・姓・電話・メールとも引き継がれていた |
| 年齢制限「広告」 | - | はい | - | unchanged | 作成後にウィザードを開いて 7 ステップとも未回答 0 件・`advertising=true`。キャンセルで閉じた |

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

- [x] `MARKETING_VERSION` = `1.1.8` (公開中・基準タグより高い。pbxproj 6 箇所すべて) ← ITMS-90186 / 90062 対策
  - 担当: Claude
  - 取り方: `/bin/bash scripts/release-status.sh` と `grep -c 'MARKETING_VERSION = 1.1.8;' app/OtetsudaiCoin.xcodeproj/project.pbxproj`
  - 証拠: 2026-12-02、main `5d92d5a`。`公開中: 1.1.7 (JP 2026-11-24 / US 1.1.7 2026-11-24)`・`基準タグ: v1.1.7  最新タグ: v1.1.7 (一致)`。grep -c は `6`
- [x] `CURRENT_PROJECT_VERSION` が TestFlight の最新ビルド以上 ← ITMS-90478 対策
  - 担当: Claude
  - 取り方: pbxproj の値と、TestFlight (ASC) の最新ビルド番号を並べる。Xcode Cloud が採番するので pbxproj は下限
  - 証拠: 2026-12-02。pbxproj は 6 箇所とも `154`、TestFlight の 1.1.8 は build 154〜158 (最新 158、すべて提出準備完了)。Xcode Cloud が pbxproj の 154 を下限に採番しており、158 のアップロードは ITMS-90478 なしで通った
- [x] `release-version-bump-check.yml` が green
  - 担当: Claude
  - 取り方: bump PR の `gh pr checks 335` で `Verify version bump` が pass。短時間の pass は skip のことがあるので、`gh run view {run id} --log | grep -E 'HEAD :|BASE :|check passed'` で比較の行まで写す
  - 証拠: 2026-12-02 に読んだ。`Verify version bump	pass	5s` (run 46216795193)。ログ: `HEAD : MARKETING_VERSION=1.1.8 CURRENT_PROJECT_VERSION=154` / `BASE : MARKETING_VERSION=1.1.6 CURRENT_PROJECT_VERSION=136` / `Version bump check passed` (BASE が 1.1.6 なのは、PR #335 の時点で `v1.1.7` タグがまだ無かったため。公開中の 1.1.7 より高いことは上の項目で確かめた)
- [x] ビルド元の commit でユニットテストが green
  - 担当: Claude (この workflow はユニットテストを流さないので、ローカルで流す)
  - 取り方: 提出する build のビルド元 commit で `xcodebuild test ... > "$LOG" 2>&1; grep -E -A6 '\*\* TEST|Failing tests:' "$LOG"` (skill `running-xcodebuild-tests-and-date-fixtures` の形)
  - 証拠: 2026-12-02 14:23〜14:25。main `5d92d5a` (`git diff 636641d 5d92d5a -- app/` は 0 行なので、アプリのコードはビルド元 `636641d` と同じ) で `-only-testing:OtetsudaiCoinTests`、iPhone 17 Pro (iOS 26.5) Simulator。`** TEST SUCCEEDED **`、673 件 passed・0 件 failed。手元は Xcode 26.6 で、build 158 を作った Xcode 27.2 とは別
- [x] ja / en 両方のロケールで起動する
  - 担当: Claude (Simulator。`ios-simulator-locale-testing` skill で `-AppleLanguages` を起動ごとに切り替える)
  - 取り方: ビルド元 commit を ja / en で起動し、各ロケールで最初に見えた画面のスクショを Read で目視する。証拠には日付・端末・commit と、各ロケールで見えた文言を書く (例「ja: ホームに『おてつだいコイン』／en: ホームに『Otetsudai Coin』」)
  - 証拠: 2026-12-02、上のテストと同じ Debug ビルド (`5d92d5a`) を iPhone 17 Pro (iOS 26.5) Simulator で起動。ja: ホームに「おてつだいコイン」「お子様を選択」、タブ「ホーム／記録／設定」／en: ホームに「OtetsudaiCoin」「Select Child」、タブ「Home／Record／Settings」。あわせて、提出する build 158 そのもの (TestFlight から入れたもの) を iPhone 16 Pro (iOS 27.2.1) で `devicectl` から既定 (ja) と `-AppleLanguages (en)` で起動し、どちらも 8 秒後にプロセスが残っていた (画面の文言は実機では見ていない)

### App Store Connect

- [x] `asc-submission-prep` の dry-run 差分表を確認し、一括 OK (人) — 2026-12-02、確認ページで build 158 を選び、チャットの選択式で「表どおりまとめて書き込む」
- [x] バージョン `1.1.8` を作成、ビルドを紐付け (build 158) — 2026-12-02、再読み込みでサイドバー「1.1.8 提出準備中」・ビルド欄「158 / 1.1.8」
- [x] 審査ノート (§ 2.2) を入力し、再読み込みして全文一致を確認 — 677 字で一致
- [x] プロモーションテキストが空なら前の版の値を入れ直し、再読み込みして全文一致を確認 — 空ではなく、1.1.7 の値 (ja 56 字 / en 132 字) が引き継がれていた。書き込みなし
- [x] What's New (ja § 2.1 / en § 2.3) を入力し、再読み込みして全文一致を確認 (「無効な文字」エラーなし) — ja 238 字 / en 450 字で一致、エラー表示なし
- [x] 年齢制限: 「広告」=「はい」(人) — 回答は前の版のまま変えていない。2026-12-02 のバージョン作成後に Claude がウィザードを読み、7 ステップとも未回答 0 件・`advertising=true` (キャンセルで閉じ、書き込みなし)
- [x] App Privacy・輸出コンプライアンスを確認 (人) — 2026-12-02、オーナーがチャットの選択式で「今の申告のままでよい」と回答。そのとき見せた事実: App プライバシーは 7 か月前に公開した申告のまま (デバイス ID・サードパーティ広告・ユーザーに関連付けない、の 1 種類。エラー表示なし)、pbxproj に `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO`、build 158 の紐付けで輸出コンプライアンスの質問は出なかった

### 提出

- [x] 「審査用に追加」→「審査へ提出」(2026-12-02 15:00 JST。オーナーがチャットで「審査は出して OK」と依頼し、Claude が操作。提出物の下書きは「iOS アプリ 1.1.8 / 1.1.8 (158)」の 1 項目だけで、質問のダイアログは出なかった。「1項目が提出されました」の後に再読み込みして、サイドバーが「1.1.8 審査待ち」)
  - 未確認: iPad の iOS 27 での起動 (手元に Xcode 27 が無く、iOS 27 の Simulator を用意できなかった。オーナーに伝えたうえで提出)

## 4. 完了後タスク

次の 2 つは **bump PR の merge → タグの push** の順で行う (v1.1.5 手順書 § 4 / PR #273)。

- [x] **承認されたら**、次の version への bump PR を他の PR より先に merge する (Xcode Cloud の train closed 対策、#235) ※ 2026-12-04、PR #355 (1.1.9 / build 160) を 04:15Z に merge (`578e842`)。CI の `Verify version bump` は `HEAD : MARKETING_VERSION=1.1.9 CURRENT_PROJECT_VERSION=160` / `BASE : MARKETING_VERSION=1.1.7 CURRENT_PROJECT_VERSION=141` / `Version bump check passed`。公開 (US 2026-12-02 20:15Z) から約 32 時間。その間に main へ merge した PR は 0 件。2026-12-03 21:00 UTC の Published Version Check が bump 忘れで失敗して検出していた (#306)。build 160 は「提出時の TestFlight の最新は 158、その後 `app/` を変えた #349 の merge で 159 が作られた可能性」からの下限で、ASC の画面では確かめていない
- [x] bump PR の merge 後すぐ `git tag -a v1.1.8 -m "v1.1.8" 636641d && git push origin v1.1.8` (`636641d` = build 158 のビルド元) (承認前にタグを打たない) ※ 2026-12-04、push 済み。`git rev-parse v1.1.8^{commit}` = `636641d`
- [x] 公開後に `scripts/release-status.sh` で 1.1.8 を実測する ※ 2026-12-04、公開中 1.1.8 (JP / US とも 2026-12-03)。タグ v1.1.8 と一致、GitHub Release あり、判定 ok。未出荷は fix 1 件 (#349 / #346)
- [x] GitHub Release を作成 (§ 2.1 / § 2.3) ※ 2026-12-04、https://github.com/es0612/OtetsudaiCoin/releases/tag/v1.1.8 。本文は § 2.1 / § 2.3 のコードブロックの中身と「App Store build 158 (source: 636641d)」
- [ ] `release-retrospective` skill で振り返り

## 5. 振り返り (Retrospective)

(公開後に `release-retrospective` skill で記入。物差し: テーマ (#341) の merge から公開までの日数。1.1.7 のおまけは 16 日)
