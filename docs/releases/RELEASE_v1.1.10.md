# v1.1.10 リリース手順書

ステータス: **公開済み** (2026-12-18 22:42 JST ごろに **build 165** (`6c38964` から Xcode Cloud が作ったもの) で審査へ提出し、2026-12-19 05:52 JST に公開 (iTunes Lookup の US。JP は 2026-12-19 12:26 JST の時点で 1.1.9 表示)。§ 4 は GitHub Release と振り返りが残り)

このドキュメントは v1.1.10 を App Store Connect (ASC) へ提出するための手順書です。ASC への入力は `asc-submission-prep` skill (Chrome 経路) で行い、「審査へ提出」は人が押すか、人のチャットでの依頼を受けて Claude が押します。

## 0. 前提条件

- ASC で公開中: **1.1.9** (2026-12-07 公開、JP / US)。2026-12-18 に `scripts/release-status.sh` で実測。前回公開から 11 日
- 基準タグ: `v1.1.9` (最新タグと一致)
- Marketing Version: **1.1.10** (承認済み 1.1.9 の train を閉じるため #362 で bump 済み)
- Build Number: pbxproj は **163** (Xcode Cloud の採番の下限)。提出するのは **build 165** (Xcode Cloud、`6c38964` (#367 の merge commit) から。Xcode 27.2。TestFlight の 1.1.10 は build 163〜165 で、163 は #362 の bump だけ、164 は #365 まで (#367 を含まない))
  - `6c38964` の Xcode Cloud「Archive - iOS」は success (2026-12-11 08:09 UTC、`gh api .../commits/6c38964/check-runs` で確認)。その後の `97d6734` (#371) は skill の文書だけで `app/` に触れていない
- ASC Age Rating で「広告」=「はい」(#86、AdMob 統合済みのため必須)
- 今回のテーマ: 設定で消した・無効にしたお手伝いが記録画面で選ばれたまま残る不具合の修正 (#364)。steering の「利用者に見えるテーマが 1 つ merge されたら出す」(2026-11-29) に沿う

> 着手前に公開中の version を実測する (CLAUDE.md「公開中の version を実測」ルール):
>
> ```bash
> /bin/bash scripts/release-status.sh
> ```

### 1.1.9 (build 162 = `6586512`) からの変更

| PR | issue | 内容 |
| --- | --- | --- |
| #365 | #364 | 設定で消した・無効にしたお手伝いを、記録画面で選んだままにしない。名前・単価を変えたときは新しい値で選んだままにする。保存に失敗した変更を残さず、後の保存に響かないようにする |
| #367 | #302 | 広告の内容を G までに絞り、子ども向け (COPPA) として扱う (画面は変わらない。出る広告の種類が変わる可能性がある) |

docs・skill だけの変更 (#362 の bump・#363・#371) は利用者に見えないので表に入れない。入れないもの: #366・#368・#369 (未着手)。

## 1. App Store Connect での作業 (`asc-submission-prep`)

| 手順 | 担当 | 備考 |
| --- | --- | --- |
| dry-run で差分表を作る | Claude | 書き込み 0 件 |
| 差分表の一括 OK | 人 | 表に無い書き込みはしない |
| バージョン `1.1.10` の作成 | Claude (OK 後) | 作成したバージョンは消せない |
| What's New (ja / en) の入力 | Claude (OK 後) | § 2 の文面 |
| ビルドの紐付け | Claude (OK 後) | バージョン 1.1.10・build 165 |
| App Privacy・輸出コンプライアンス・年齢制限の確認 | **人** | 申告なので Claude は回答しない |
| **§ 3 の空欄が 0 件であることを確かめる** | Claude | 下のコマンドが `ok: ... (§ 3 の空欄 0 件 ...)` と出す。`warn:` で空欄が出たら「審査へ提出」に進まず、その項目を人に見せる (#290) |
| 「審査用に追加」→「審査へ提出」 | **人** (チャットでの依頼があれば Claude) | |

提出前の空欄チェック (`### 提出` より前の § 3 で、未チェックの項目と空の証拠欄を、ファイルの行番号つきで出す):

```bash
/bin/bash scripts/release-doc-check.sh docs/releases/RELEASE_v1.1.10.md
```

同じ script を CI (`release-doc-check.yml`) が手順書を変える PR で流す。「### 提出」が `[x]` なのに空欄がある PR は失敗する (#306)。ただし CI が止められるのは提出を**記録する** PR で、提出そのものではない。提出の前に止めるのは、上の表のこの手順。

### 1.1 スクリーンショット

変更しない。#365 は記録画面の選択状態の扱いだけで、見た目と文言は変えていない (コミットメッセージ「文言は既存キーを使う・見た目は変えていない」)。#367 は広告の設定だけで、画面は変わらない。

### 1.2 変更しない項目

アプリ名・サブタイトル・説明文・キーワード・プロモーションテキスト・サポート URL・価格・配信地域・スクリーンショット。

> 新バージョンを作るとプロモーションテキストが ja / en とも空になることがある (v1.1.5・v1.1.6 で発生)。dry-run で空なら前の版の値を入れ直す。

> #367 で広告を子ども向け (COPPA) として扱うようにしたが、App Privacy の申告 (データの収集) は変えない想定。変える必要があるかは人が判断する (§ 3「App Privacy・輸出コンプライアンス」)。

### 1.3 dry-run の結果 (2026-12-18、書き込み 0 件)

ASC はログアウトしていたので、人がログインしてから読んだ。

| 項目 | ロケール | ASC 現在値 | リポ値 | 分類 | 入力元 |
| --- | --- | --- | --- | --- | --- |
| バージョン | - | 1.1.9 (配信準備完了) のみ。1.1.10 なし | 1.1.10 | create-version | pbxproj `MARKETING_VERSION` |
| ビルド | - | (1.1.10 が無いので未紐付け) | build 165 (`6c38964`、提出準備完了、期限まで 83 日。Archive - iOS・ポストアクション「TestFlight 内部テスト - iOS」とも成功) | update | TestFlight / Xcode Cloud |
| What's New | ja / en | 1.1.9 の文 (ja 198 字 / en 409 字) | § 2.1 / § 2.3 | update | この手順書 |
| 審査ノート | - | 1.1.9 の文 (645 字) | § 2.2 | update | この手順書 |
| プロモーションテキスト | ja / en | 1.1.9 は ja 56 字 / en 132 字 | 前の版の値 | 作成後に空なら update | 前の版の ASC 値 |
| 連絡先 | - | 名・姓・電話・メールとも入っている | - | 作成後に空なら人が入力 | - |
| 年齢制限「広告」 | - | 7 ステップとも未回答 0 件・広告 = はい (「表示」で開き、キャンセルで閉じた) | はい | unchanged (作成後に再確認) | #86 |
| App プライバシー | - | エラー表示なし。申告は「デバイス ID・ユーザに関連付けない・サードパーティ広告」の 1 種類。プライバシーポリシー URL あり | 変えない想定 | unchanged (#367 で変えるかは人が判断) | - |

範囲外で気づいたこと: バージョンのページに「中国本土での配信にはセキュリティアセスメントが必要」「AIGC サービスの申告が必要」の帯が出ていた (既存アプリは 2027-01-31 までに対応)。このアプリが中国本土で配信されているかは未確認。

## 2. 文言ドラフト

### 2.1 このバージョンの新機能 (What's New) — ja

> 対象は 1.1.9 (公開中) → 1.1.10 の差分。
>
> ⚠️ **ja でも絵文字は使えない** (2026-09-27 実測)。見出しは【】で表す。

```text
バージョン 1.1.10 では、記録画面のお手伝いの選択の不具合を直しました

【改善】
・設定で消したり無効にしたりしたお手伝いが、記録画面で選ばれたまま残ることがある不具合を直しました
・お手伝いの名前やコインの数を変えたとき、記録画面で選んでいるお手伝いにも新しい内容が出るようにしました

引き続きおてつだいコインを楽しんでお使いください！
```

### 2.2 審査ノート (Review Notes)

```text
v1.1.10 の主な変更点 (公開中の v1.1.9 からの差分):
- A chore that was deleted or disabled in Settings no longer stays selected on the Record screen. If a selected chore's name or coin value is changed, the Record screen shows the new values.
- Ads are now limited to content rated G and requested as child-directed (COPPA). The ad placement has not changed.

This app does not require sign-in. No children are pre-registered (default chores are); please add a child from the Home screen or the Settings tab to try recording chores.
If you would like to verify the English localization, please run the app with the system language set to English.
```

### 2.3 What's New (en)

> ⚠️ **plain text only, no emojis** (#85)。

```text
Version 1.1.10 fixes how chores stay selected on the Record screen.

Improvements
- A chore you deleted or disabled in Settings no longer stays selected on the Record screen.
- If you change a chore's name or coin value, the chore selected on the Record screen now shows the new values.

Thank you for using Otetsudai Coin!
```

## 3. 提出前チェックリスト

> 各項目は「担当・取り方・証拠」の 3 点で書く。証拠を書いてから `- [x]` にする。v1.1.3〜v1.1.6 の 4 版で、「`release-version-bump-check.yml` が green」「ユニットテストが green」「ja / en で起動」のどれかが未チェックのまま提出された (ja / en は 4 版連続。#290)。
> 提出の直前に、§ 1 の作業表にあるコマンド (`scripts/release-doc-check.sh`) を流し、§ 3 の空欄が 0 件であることを確かめる。やらずに提出する項目は、チェックを付けずに項目の行へ `未実施: <理由>` と書く。

### コード / プロジェクト

- [x] `MARKETING_VERSION` = `1.1.10` (公開中・基準タグより高い。pbxproj 6 箇所すべて) ← ITMS-90186 / 90062 対策
  - 担当: Claude
  - 取り方: `/bin/bash scripts/release-status.sh` と `grep -c 'MARKETING_VERSION = 1.1.10;' app/OtetsudaiCoin.xcodeproj/project.pbxproj`
  - 証拠: 2026-12-18、公開中 1.1.9 (JP / US 2026-12-07)、基準タグ v1.1.9。`grep -c` は 6
- [x] `CURRENT_PROJECT_VERSION` が TestFlight の最新ビルド以上 ← ITMS-90478 対策
  - 担当: Claude
  - 取り方: pbxproj の値と、TestFlight (ASC) の最新ビルド番号を並べる。Xcode Cloud が採番するので pbxproj は下限
  - 証拠: 2026-12-18、pbxproj 163、TestFlight の 1.1.10 の最新は build 165 (提出に使う)
- [x] `release-version-bump-check.yml` が green
  - 担当: Claude
  - 取り方: bump PR の `gh pr checks 362` で `Verify version bump` が pass。短時間の pass は skip のことがあるので、`gh run view {run id} --log | grep -E 'HEAD :|BASE :|check passed'` で比較の行まで写す
  - 証拠: 2026-12-18、PR #362 の run 47949336876: `HEAD : MARKETING_VERSION=1.1.10 CURRENT_PROJECT_VERSION=163` / `BASE : MARKETING_VERSION=1.1.8 CURRENT_PROJECT_VERSION=154` / `Version bump check passed` (BASE が 1.1.8 なのは比較基準の取り方によるもので、理由は未確認。1.1.10 は公開中の 1.1.9 より高い)
- [x] ビルド元の commit でユニットテストが green
  - 担当: Claude (この workflow はユニットテストを流さないので、ローカルで流す)
  - 取り方: 提出する build のビルド元 commit (`6c38964`) で `xcodebuild test ... > "$LOG" 2>&1; grep -E -A6 '\*\* TEST|Failing tests:' "$LOG"` (skill `running-xcodebuild-tests-and-date-fixtures` の形)
  - 証拠: 2026-12-18、`6c38964` の使い捨て worktree、iPhone 17 Pro / iOS 26.5 (Simulator)。`** TEST SUCCEEDED **`、xcresult の集計で 704 passed / failed 0 / skipped 0
- [x] ja / en 両方のロケールで起動する
  - 担当: Claude (Simulator。`ios-simulator-locale-testing` skill で `-AppleLanguages` を起動ごとに切り替える)
  - 取り方: ビルド元 commit を ja / en で起動し、各ロケールで最初に見えた画面のスクショを Read で目視する。証拠には日付・端末・commit と、各ロケールで見えた文言を書く (例「ja: ホームに『おてつだいコイン』／en: ホームに『Otetsudai Coin』」)
  - 証拠: 2026-12-18、iPhone 17 Pro / iOS 26.5 (Simulator)、`6c38964`、起動引数 `--uitesting --in-memory-store`。ja: ホームに「おてつだいコイン」「お子様を選択」、タブ「ホーム / 記録 / 設定」／en: ホームに「OtetsudaiCoin」「Select Child」、タブ「Home / Record / Settings」(子どもの名前はサンプルデータなので en でも日本語)。スクショ `docs/screenshots/verification/364-20261218/z364-4-launch-ja` / `-en` (gitignored)
- [x] #364 の修正を Simulator の画面で確かめる (merge の時点で確かめたのはユニットテストまで)
  - 担当: Claude (Simulator。tab の切り替えと sheet の操作が要るので一時 UITest で行い、テストは commit しない)
  - 取り方: ビルド元 commit で、(1) 記録タブで子どもとお手伝いを選ぶ → 設定のタスク管理でそのお手伝いを削除 → 記録タブに戻ると選択が外れ、「記録する」が押せない。(2) 同じ手順で無効にした場合も外れる。(3) 名前・単価を変えた場合は、新しい値で選んだまま。各場面のスクショを Read で目視する
  - 証拠: 2026-12-18、iPhone 17 Pro / iOS 26.5 (Simulator)、`6c38964` (使い捨ての worktree・一時 UITest、commit しない)。3 場面とも記録タブで太郎と「お風呂を入れる」を選んでから開始 (バー「太郎さんの「お風呂を入れる」 10コイン」)。(1) 削除: 戻るとお手伝いの選択が外れ、バー「お手伝いする人とタスクを選んでください」、「記録する」は押せない。(2) 無効: 一覧に「お風呂を入れる 無効 10コイン」が残り、記録タブでは (1) と同じく選択が外れ押せない。(3) 名前・単価を「お風呂そうじ」・77 に変更: 選んだままバー「太郎さんの「お風呂そうじ」 77コイン」、「記録する」は押せる。UITest は xcresult の集計で 4 件 passed / failed 0 / skipped 0。スクショ 12 枚は `docs/screenshots/verification/364-20261218/` (gitignored)

### App Store Connect

- [x] `asc-submission-prep` の dry-run 差分表を確認し、一括 OK (人) — 2026-12-18 13:31 UTC、shinya が決定カードで「書き込む（提出はしない）」を選択
- [x] バージョン `1.1.10` を作成、ビルドを紐付け (build 165) — 2026-12-18、ダイアログなし。再読み込みでビルド欄「165 / 1.1.10」、輸出コンプライアンスの質問は出なかった。サイドバー「1.1.10 提出準備中」
- [x] 審査ノート (§ 2.2) を入力し、再読み込みして全文一致を確認 — 630 字、SHA-256 先頭 856f0c8d1f137105 で一致
- [x] プロモーションテキストが空なら前の版の値を入れ直し、再読み込みして全文一致を確認 — 1.1.9 から引き継がれていた (ja 56 字 / en 132 字)。書き込みなし。連絡先も 4 項目とも引き継ぎ
- [x] What's New (ja § 2.1 / en § 2.3) を入力し、再読み込みして全文一致を確認 (「無効な文字」エラーなし) — ja 174 字 (SHA-256 先頭 12f99f59611af0be) / en 323 字 (f97d48d8e8eb7d93) で一致。エラーなし
- [x] 年齢制限: 「広告」=「はい」(人) — 2026-12-18、1.1.10 作成後に「編集」で開き未回答 0・広告 = はいを読み、キャンセル。13:36 UTC に shinya が決定カードで「このままで OK」
- [x] App Privacy・輸出コンプライアンスを確認 (人) — 2026-12-18 13:36 UTC、shinya が決定カードで「このままで OK」(App Privacy は変えない。#367 は広告の要求を絞っただけで、集めるデータは変わらない)。ビルドの紐付けで輸出コンプライアンスの質問は出なかった

### 提出

- [x] 「審査用に追加」→「審査へ提出」(2026-12-18 22:42 JST ごろ、shinya の決定カード「このままでOK・提出して」(13:36 UTC) を受けて Claude が操作。提出物は「iOSアプリ 1.1.10 / 1.1.10 (165)」の 1 件だけ。質問ダイアログは出なかった。「1項目が提出されました」の後、再読み込みでサイドバーは「1.1.10 審査待ち」「1.1.9 配信準備完了」。押す前に `release-doc-check.sh` で空欄 0 件、ASC でビルド 165 と What's New ja・審査ノートのハッシュ一致を確認。あわせて `6c38964` を Xcode 27.2 の Release でビルドし、iOS 27.2 の Simulator (iPhone 18 Pro・iPad Pro 13-inch (M5)) で ja / en とも起動 (オンボーディング「おてつだいコインへようこそ！」/「Welcome to OtetsudaiCoin!」、.ips なし)。手元のビルドで、build 165 の実物ではない)

## 4. 完了後タスク

次の 2 つは **bump PR の merge → タグの push** の順で行う (v1.1.5 手順書 § 4 / PR #273)。

- [x] **承認されたら**、次の version (1.1.11) への bump PR を他の PR より先に merge する (Xcode Cloud の train closed 対策、#235) — PR #374 (1.1.11 / build 166) を 2026-12-19 08:00 JST に merge (`5283f87`)。Unit Tests・Verify version bump とも pass
- [x] bump PR の merge 後すぐ `git tag -a v1.1.10 -m "v1.1.10" 6c38964 && git push origin v1.1.10` (承認前にタグを打たない) — 2026-12-19 08:25 JST に Mac から push。`refs/tags/v1.1.10^{}` = `6c38964`。クラウドのセッションからはタグの push が拒否された
- [x] 公開後に `scripts/release-status.sh` で 1.1.10 を実測する — 2026-12-19 12:26 JST、iTunes Lookup の US が 1.1.10 (2026-12-18T20:52:48Z)、JP はまだ 1.1.9
- [ ] GitHub Release を作成 (§ 2.1 / § 2.3)
- [x] #364 を、公開を確かめてから close — 2026-12-19 に close
- [ ] #302 は、AdMob の fill rate と表示回数を公開の前後で比べてから close (比べ方は #302 の 2026-12-11 のコメント)
- [ ] `release-retrospective` skill で振り返り

## 5. 振り返り (Retrospective)

{`release-retrospective` skill で記入}
