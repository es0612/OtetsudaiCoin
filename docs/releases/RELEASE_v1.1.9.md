# v1.1.9 リリース手順書

ステータス: **done** (2026-12-06 12:38 に **build 162** (#358 の merge commit `6586512` から Xcode Cloud が作ったもの) で審査へ提出し、2026-12-07 04:47 JST に公開 (JP / US)。§ 4 は 2026-12-08 に実施。振り返り § 5 は未記入)

このドキュメントは v1.1.9 を App Store Connect (ASC) へ提出するための手順書です。ASC への入力は `asc-submission-prep` skill (Chrome 経路) で行い、「審査へ提出」は人が押すか、人のチャットでの依頼を受けて Claude が押します。

## 0. 前提条件

- ASC で公開中: **1.1.8** (2026-12-03 公開、JP / US)。2026-12-06 に `scripts/release-status.sh` で実測。前回公開から 3 日
- 基準タグ: `v1.1.8` (最新タグと一致。GitHub Release もあり)
- Marketing Version: **1.1.9** (承認済み 1.1.8 の train を閉じるため #355 で bump 済み。pbxproj 6 箇所)
- Build Number: pbxproj は **160** (Xcode Cloud の採番の下限)。提出するのは **build 162** (Xcode Cloud、`6586512` から。Xcode 27.2 (27B52)。TestFlight の 1.1.9 は build 160〜162 で、160・161 は #357・#358 より前)
- ASC Age Rating で「広告」=「はい」(#86、AdMob 統合済みのため必須)
- 今回のテーマ: 記録の日付と記録の編集の不具合 3 件 (#346・#353・#354)。steering の「利用者に見えるテーマが 1 つ merge されたら出す」(2026-11-29) に沿う

> 着手前に公開中の version を実測する (CLAUDE.md「公開中の version を実測」ルール):
>
> ```bash
> /bin/bash scripts/release-status.sh
> ```

### 1.1.8 (build 158 = `636641d`) からの変更

| PR | issue | 内容 |
| --- | --- | --- |
| #349 | #346 | 記録の編集を日付だけにし、未来の日付を選べない・保存しないようにする (時刻は 12:00 にそろえる) |
| #357 | #354 | 日をまたいで記録画面を開いたとき、記録日が「前の今日」なら今日に合わせ直す |
| #358 | #353 | 無効にしたお手伝いの記録を編集しても、別のお手伝いに書き換わらないようにする |

docs・skill だけの変更 (#344・#345・#347・#348・#355 の bump・#356) は利用者に見えないので表に入れない。

## 1. App Store Connect での作業 (`asc-submission-prep`)

| 手順 | 担当 | 備考 |
| --- | --- | --- |
| dry-run で差分表を作る | Claude | 書き込み 0 件 |
| 差分表の一括 OK | 人 | 表に無い書き込みはしない |
| バージョン `1.1.9` の作成 | Claude (OK 後) | 作成したバージョンは消せない |
| What's New (ja / en) の入力 | Claude (OK 後) | § 2 の文面 |
| ビルドの紐付け | Claude (OK 後) | バージョン 1.1.9・build 162 |
| App Privacy・輸出コンプライアンス・年齢制限の確認 | **人** | 申告なので Claude は回答しない |
| **§ 3 の空欄が 0 件であることを確かめる** | Claude | 下のコマンドが `ok: ... (§ 3 の空欄 0 件 ...)` と出す。`warn:` で空欄が出たら「審査へ提出」に進まず、その項目を人に見せる (#290) |
| 「審査用に追加」→「審査へ提出」 | **人** (チャットでの依頼があれば Claude) | |

提出前の空欄チェック (`### 提出` より前の § 3 で、未チェックの項目と空の証拠欄を、ファイルの行番号つきで出す):

```bash
/bin/bash scripts/release-doc-check.sh docs/releases/RELEASE_v1.1.9.md
```

同じ script を CI (`release-doc-check.yml`) が手順書を変える PR で流す。「### 提出」が `[x]` なのに空欄がある PR は失敗する (#306)。ただし CI が止められるのは提出を**記録する** PR で、提出そのものではない。提出の前に止めるのは、上の表のこの手順。

### 1.1 スクリーンショット

変更しない。3 件とも、ASC のスクショ (ホーム・記録・設定の 3 画面) に写る部分を変えていない。#357 は記録画面の日付の扱いだけで、レイアウトは変わらない。#349・#358 は記録の編集画面 (スクショ対象外) の変更。

### 1.2 変更しない項目

アプリ名・サブタイトル・説明文・キーワード・プロモーションテキスト・サポート URL・価格・配信地域・スクリーンショット。

> 新バージョンを作るとプロモーションテキストが ja / en とも空になることがある (v1.1.5・v1.1.6 で発生)。dry-run で空なら前の版の値を入れ直す。

### 1.3 dry-run と書き込みの結果 (2026-12-06)

dry-run (書き込み 0 件) の差分表をチャットの選択式で出し、人が一括 OK した後に書き込んだ。バージョンの作成で「+」を押したとき、1 回目は本文のない「契約の更新」ダイアログ (OK だけ) が出た。developer.apple.com の Program License Agreement は同意日 2026-11-01 (発効日 2026-10-30)、ASC の無料・有料アプリ契約は「有効」で、2 回目は「新規バージョン」のダイアログが開いた。

| 項目 | ロケール | dry-run 時の ASC | 書く値 | 分類 | 書き込み後の読み戻し |
| --- | --- | --- | --- | --- | --- |
| バージョン | - | 1.1.8 (配信準備完了) のみ | 1.1.9 | create-version | サイドバー「1.1.9 提出準備中」 |
| ビルド | - | - | build 162 (1.1.9、`6586512`、Xcode 27.2、提出準備完了、期限切れまで 90 日) | update | ビルド欄「162 / 1.1.9」。輸出コンプライアンスの質問は出なかった |
| What's New | ja / en | 1.1.8 の文 (ja 238 字) | § 2.1 / § 2.3 | update | 再読み込みで全文一致 (ja 198 字 / en 409 字)。エラー表示なし |
| 審査ノート | - | 1.1.8 の文 (677 字) | § 2.2 | update | 再読み込みで全文一致 (645 字) |
| プロモーションテキスト | ja / en | 1.1.8 は ja 56 字。作成後に読む | - | unchanged | 1.1.8 の値が引き継がれていた (ja 56 字 / en 132 字)。書き込みなし |
| 連絡先 | - | 1.1.8 は名・姓・電話・メールとも入っている。作成後に読む | - | unchanged | 名・姓・電話・メールとも引き継がれていた |
| 年齢制限「広告」 | - | 7 ステップとも未回答 0 件・`advertising=true` (編集中のバージョンが無いので「表示」で開き、キャンセルで閉じた) | - | unchanged | 作成後に「編集」でウィザードを開き、7 ステップとも未回答 0 件・`advertising=true`。キャンセルで閉じた |
| App プライバシー | - | エラー表示なし。プライバシーポリシー URL あり | - | unchanged | 書き込みなし |

## 2. 文言ドラフト

### 2.1 このバージョンの新機能 (What's New) — ja

> 対象は 1.1.8 (公開中) → 1.1.9 の差分。
>
> ⚠️ **ja でも絵文字は使えない** (2026-09-27 実測)。見出しは【】で表す。

```text
バージョン 1.1.9 では、記録の日付と記録の編集の不具合を直しました

【改善】
・記録の編集で、未来の日付を選べないようにしました。選ぶのは日付だけになりました
・無効にしたお手伝いの記録を編集しても、別のお手伝いに変わらないようにしました
・前の晩から開いたままのアプリで翌朝に記録しても、前の日ではなく今日の記録になるようにしました

引き続きおてつだいコインを楽しんでお使いください！
```

### 2.2 審査ノート (Review Notes)

```text
v1.1.9 の主な変更点 (公開中の v1.1.8 からの差分):
- When editing a record, only the date can be changed, and future dates can no longer be selected or saved.
- Editing a record whose chore has been disabled no longer changes it to a different chore.
- If the app stays open overnight, chores recorded the next morning are saved for the new day instead of the previous day.

This app does not require sign-in. No children are pre-registered (default chores are); please add a child from the Home screen or the Settings tab to try recording chores.
If you would like to verify the English localization, please run the app with the system language set to English.
```

### 2.3 What's New (en)

> ⚠️ **plain text only, no emojis** (#85)。

```text
Version 1.1.9 fixes record dates and editing records.

Improvements
- When editing a record, you now choose only the date, and future dates can no longer be selected.
- Editing a record of a disabled chore no longer changes it to a different chore.
- If the app was left open overnight, chores recorded the next morning are now saved for today instead of the previous day.

Thank you for using Otetsudai Coin!
```

## 3. 提出前チェックリスト

> 各項目は「担当・取り方・証拠」の 3 点で書く。証拠を書いてから `- [x]` にする。v1.1.3〜v1.1.6 の 4 版で、「`release-version-bump-check.yml` が green」「ユニットテストが green」「ja / en で起動」のどれかが未チェックのまま提出された (ja / en は 4 版連続。#290)。
> 提出の直前に、§ 1 の作業表にあるコマンド (`scripts/release-doc-check.sh`) を流し、§ 3 の空欄が 0 件であることを確かめる。やらずに提出する項目は、チェックを付けずに項目の行へ `未実施: <理由>` と書く。

### コード / プロジェクト

- [x] `MARKETING_VERSION` = `1.1.9` (公開中・基準タグより高い。pbxproj 6 箇所すべて) ← ITMS-90186 / 90062 対策
  - 担当: Claude
  - 取り方: `/bin/bash scripts/release-status.sh` と `grep -c 'MARKETING_VERSION = 1.1.9;' app/OtetsudaiCoin.xcodeproj/project.pbxproj`
  - 証拠: 2026-12-06、`release-status.sh` が「公開中: 1.1.8 (JP 2026-12-03 / US 1.1.8 2026-12-03)」「最新タグ: v1.1.8 (一致)」。`grep -c` は 6
- [x] `CURRENT_PROJECT_VERSION` が TestFlight の最新ビルド以上 ← ITMS-90478 対策
  - 担当: Claude
  - 取り方: pbxproj の値と、TestFlight (ASC) の最新ビルド番号を並べる。Xcode Cloud が採番するので pbxproj は下限
  - 証拠: 2026-12-06。pbxproj は 6 箇所とも `160`、TestFlight の 1.1.9 は build 160〜162 (最新 162、すべて提出準備完了)。Xcode Cloud が pbxproj の 160 を下限に採番しており、162 のアップロードは ITMS-90478 なしで通った
- [x] `release-version-bump-check.yml` が green
  - 担当: Claude
  - 取り方: bump PR の `gh pr checks 355` で `Verify version bump` が pass。短時間の pass は skip のことがあるので、`gh run view {run id} --log | grep -E 'HEAD :|BASE :|check passed'` で比較の行まで写す
  - 証拠: run `47264151817` (2026-12-04) のログ「HEAD : MARKETING_VERSION=1.1.9 CURRENT_PROJECT_VERSION=160」「BASE : MARKETING_VERSION=1.1.7 CURRENT_PROJECT_VERSION=141」「Version bump check passed」。BASE が 1.1.7 なのは、その時点で v1.1.8 のタグがまだ無かったため (タグは #355 の merge 後に push)
- [x] ビルド元の commit でユニットテストが green
  - 担当: Claude (この workflow はユニットテストを流さないので、ローカルで流す)
  - 取り方: 提出する build のビルド元 commit で `xcodebuild test ... > "$LOG" 2>&1; grep -E -A6 '\*\* TEST|Failing tests:' "$LOG"` (skill `running-xcodebuild-tests-and-date-fixtures` の形)
  - 証拠: 2026-12-06 08:50〜08:51。main `6586512` (build 162 のビルド元。08:49:54 の merge の直後) で `-only-testing:OtetsudaiCoinTests`、iPhone 17 Pro (iOS 26.0) Simulator。`** TEST SUCCEEDED **`、xcresult の summary で 691 件 passed・0 件 failed (677 件 + #357 の 9 件 + #358 の 5 件)。手元の Xcode 26.6 で流したもので、build 162 を作った Xcode 27.2 とは別。この後の `aca0af6` (#359) まで `app/` の差分は 0 行
- [x] ja / en 両方のロケールで起動する
  - 担当: Claude (Simulator。`ios-simulator-locale-testing` skill で `-AppleLanguages` を起動ごとに切り替える)
  - 取り方: ビルド元 commit を ja / en で起動し、各ロケールで最初に見えた画面のスクショを Read で目視する。証拠には日付・端末・commit と、各ロケールで見えた文言を書く (例「ja: ホームに『おてつだいコイン』／en: ホームに『Otetsudai Coin』」)
  - 証拠: 2026-12-06 09:12〜09:21。`6586512` を Xcode 27.2 (`/Applications/Xcode-27.2.app` を `DEVELOPER_DIR` で指定) の Release 構成で Simulator 向けにビルドし (`DTSDKName` = `iphonesimulator27.2`、版 1.1.9)、iPhone 17 (iOS 27.2) と iPad Pro 13-inch (M5) (iOS 27.2) に入れて ja / en で起動。初回起動なのでチュートリアルが出る。iPhone ja「おてつだいコイン へようこそ！」「次へ」「チュートリアルをスキップ」／en「Welcome to OtetsudaiCoin!」「Next」「Skip Tutorial」。iPad も ja / en で同じ文言。12 秒後の `launchctl list` で 4 回とも PID あり、`DiagnosticReports` にクラッシュレポートなし。fault ログは AVAudioSession の Hang Risk (既知の #351) と Simulator の UID・WebKit の起動時間だけ。iPad ja の 1 回目は Simulator の起動直後でホーム画面のまま撮れたので、起動し直して撮った。提出する build 162 そのもの (TestFlight) は起動していない

### App Store Connect

- [x] `asc-submission-prep` の dry-run 差分表を確認し、一括 OK (人) — 2026-12-06、確認ページに差分表を載せ、チャットの選択式で「まとめて書き込む」
- [x] バージョン `1.1.9` を作成、ビルドを紐付け (build 162) — 2026-12-06、再読み込みでサイドバー「1.1.9 提出準備中」・ビルド欄「162 / 1.1.9」
- [x] 審査ノート (§ 2.2) を入力し、再読み込みして全文一致を確認 — 645 字で一致
- [x] プロモーションテキストが空なら前の版の値を入れ直し、再読み込みして全文一致を確認 — 空ではなく、1.1.8 の値 (ja 56 字 / en 132 字) が引き継がれていた。書き込みなし
- [x] What's New (ja § 2.1 / en § 2.3) を入力し、再読み込みして全文一致を確認 (「無効な文字」エラーなし) — ja 198 字 / en 409 字で一致、エラー表示なし
- [x] 年齢制限: 「広告」=「はい」(人) — 回答は前の版のまま変えていない。2026-12-06 のバージョン作成後に Claude がウィザードを読み、7 ステップとも未回答 0 件・`advertising=true` (キャンセルで閉じ、書き込みなし)
- [x] App Privacy・輸出コンプライアンスを確認 (人) — 2026-12-06、オーナーがチャットの選択式で「今の申告のままでよい」と回答。そのとき見せた事実: App プライバシーは 1.1.8 の確認時と同じ「7か月前に公開済み」でエラー表示なし、pbxproj に `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption = NO` (2 か所)、build 162 の紐付けで輸出コンプライアンスの質問は出なかった、今回の 3 件はデータの収集・送信を変えていない

### 提出

- [x] 「審査用に追加」→「審査へ提出」— 2026-12-06 12:38 JST、オーナーがチャットで「あなたが提出してください。」と依頼し、Claude が Chrome で操作。押す前に、アプリ名「お手伝いコイン」・`iOSアプリ バージョン 1.1.9`・サイドバー「1.1.9 提出準備中」・ビルド欄 162 を読み戻し、`scripts/release-doc-check.sh` は § 3 の空欄 0 件。「審査用に追加」で質問のダイアログ・赤い帯は出ず、提出物の下書きは「iOSアプリ1.1.9 / 1.1.9 (162)」の 1 件だけ。「審査へ提出」→「1項目が提出されました」→ 再読み込み後のサイドバーは「1.1.9 審査待ち」。途中で ASC のサインインが切れ (authResult=FAILED)、オーナーがサインインし直してから読み戻した。中国本土向けのセキュリティアセスメント・AIGC 申告の案内 (期限 2027-01-31) が出ていたが、提出は止まらなかった

## 4. 完了後タスク

次の 2 つは **bump PR の merge → タグの push** の順で行う (v1.1.5 手順書 § 4 / PR #273)。

- [x] **承認されたら**、次の version への bump PR を他の PR より先に merge する (Xcode Cloud の train closed 対策、#235) ※ 2026-12-08、PR #362 (1.1.10 / build 163) を 00:04Z に merge (`77111c6`)。CI の `Verify version bump` は `HEAD : MARKETING_VERSION=1.1.10 CURRENT_PROJECT_VERSION=163` / `BASE : MARKETING_VERSION=1.1.8 CURRENT_PROJECT_VERSION=154` / `Version bump check passed` (BASE が 1.1.8 なのは、その時点で v1.1.9 のタグがまだ無かったため)。公開 (2026-12-06 19:47Z) から約 28 時間。その間に main へ merge した PR は 0 件。2026-12-07 02:36Z の Published Version Check (schedule) が「MARKETING_VERSION 1.1.9 が App Store で公開中の 1.1.9 より高くありません」で失敗して検出していた (#306)。build 163 は「`app/` の最後の変更が build 162 のビルド元 `6586512`」からの下限で、ASC の画面では確かめていない
- [x] bump PR の merge 後すぐ `git tag -a v1.1.9 -m "v1.1.9" 6586512 && git push origin v1.1.9` (`6586512` = build 162 のビルド元) (承認前にタグを打たない) ※ 2026-12-08、push 済み。`git rev-parse v1.1.9^{commit}` = `6586512`
- [x] 公開後に `scripts/release-status.sh` で 1.1.9 を実測する ※ 2026-12-08、公開中 1.1.9 (JP / US とも 2026-12-07)。タグ v1.1.9 と一致、GitHub Release あり、判定 ok。未出荷の feat / fix は 0 件
- [x] GitHub Release を作成 (§ 2.1 / § 2.3) ※ 2026-12-08、https://github.com/es0612/OtetsudaiCoin/releases/tag/v1.1.9 。本文は § 2.1 / § 2.3 のコードブロックの中身と「App Store build 162 (source: 6586512)」
- [x] #346・#353・#354 を、公開を確かめた根拠を書いて close する (どれも `Refs` で merge し validating にしている) ※ 2026-12-08、3 件とも App Store の lookup (公開中 1.1.9) を根拠に書いて close
- [ ] `release-retrospective` skill で振り返り

## 5. 振り返り (Retrospective)

{`release-retrospective` skill で記入}
