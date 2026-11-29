# v1.1.7 リリース手順書

このドキュメントは v1.1.7 を App Store Connect (ASC) へ提出するための手順書です。ASC への入力は `asc-submission-prep` skill (Chrome 経路) で行い、「審査へ提出」は人が押すか、人のチャットでの依頼を受けて Claude が押します。

## 0. 前提条件

- ASC で公開中: **1.1.6** (2026-10-26 公開)。2026-11-23 に `scripts/release-status.sh` (iTunes Lookup API、JP / US) で実測。前回公開から 28 日
- 基準タグ: `v1.1.6` (最新タグと一致。GitHub Release もあり)
- Marketing Version: **1.1.7** (承認済み 1.1.6 の train を閉じるため #287 で bump 済み。pbxproj 6 箇所)
- Build Number: pbxproj は **141** (Xcode Cloud の採番の下限)。提出するのは **build 153** (Xcode Cloud、#328 の merge commit `9ccacb4` から 2026-11-23 20:29 に開始。#327 も含む)。TestFlight の 1.1.7 には 142〜152 も「提出準備完了」で並んでいる (一覧の 1 ページ目で確認) が、いずれも #327 / #328 より前の commit のビルドなので使わない (152 = #325、151 = #322。Xcode Cloud のビルド一覧の「最終コミット」で確認)。build 153 は **Xcode 27.2 (27B52)** で Archive された (手元は Xcode 26.6)。Xcode Cloud の workflow は Archive と TestFlight 内部テストだけで、テストのアクションは無い
- ASC Age Rating で「広告」=「はい」(#86、AdMob 統合済みのため必須)
- 今回のテーマ: **支払いのおまけ (#279) と、英語表示の翻訳の仕上げ**。**Core Data のモデルが v4 → v5 に変わる** (#279 でおまけの欄を追加。軽量マイグレーション。v4 のストアが今のモデルで開けることは `CoreDataModelMigrationTests.testV4StoreOpensUnderCurrentModelWithNoBonus` で確かめている。このテストは `9ccacb4` の unit 655/655 に含まれる)

> 着手前に公開中の version を実測する (CLAUDE.md「公開中の version を実測」ルール):
>
> ```bash
> /bin/bash scripts/release-status.sh
> ```

### 1.1.6 (build 140 = `86cee5d`) からの変更

利用者に見える変更だけを並べる (docs / CI / テストだけの PR は除く)。

| PR | issue | 内容 |
| --- | --- | --- |
| #297 | #279 | 月のまとめの支払いに、おまけ (額 + 褒め言葉スタンプ 4 種から 1 つ) を付けられる。払った瞬間の演出と「もらったおまけ」欄 |
| #318 | #311 | ホームの「今月のコイン」を今月稼いだ額にし、連続記録を昨日までの日数で月・年をまたいで数える |
| #305 | #301 | 履歴の期間切り替え・空状態とホームの未払いバナーを英語表示で翻訳 |
| #315 | #308 | 集計カードと未払いバナーを英語表示で翻訳し、期間の重複と案内文を直す |
| #316 | #308 | チュートリアルと子どもフォームの文言を英語表示で翻訳 |
| #295 | #280 | 記録画面のお手伝いカードで、記録済みの件数をコインと同じ行に置き、隣のカードとコインの高さをそろえる |
| #294 | #151 | 起動画面の背景を Splash にそろえ、Splash のアニメーションを「視差効果を減らす」に従わせる |
| #327 | #317 | 英語表示の記録チュートリアルで、お手伝いカードの名前が 1 行で切れるのを直す (2 行で全文。同じ行のカードと高さが揃わない件は #329) |
| #328 | #310 | 子どもの削除の確認文が名前だけになるのを直し、お手伝い・子どもの削除で「これまでの記録 N 件も消える」ことを伝える ((a) のみ。(b)(c) は #310 に残す) |

内部の変更 (利用者には見えない): #321 (#319 使われていない支払い処理の削除)、#322 (#313 テストの待ち方)、#325 (#306 CI のチェック)。

利用者に見える最後の変更は #328 (merge commit `9ccacb4`)。提出するビルドは、この commit 以降のものにする。

## 1. App Store Connect での作業 (`asc-submission-prep`)

| 手順 | 担当 | 備考 |
| --- | --- | --- |
| dry-run で差分表を作る | Claude | 書き込み 0 件 |
| 差分表の一括 OK | 人 | 表に無い書き込みはしない |
| バージョン `1.1.7` の作成 | Claude (OK 後) | 作成したバージョンは消せない |
| What's New (ja / en) の入力 | Claude (OK 後) | § 2 の文面 |
| ビルドの紐付け | Claude (OK 後) | バージョン 1.1.7・build 153 |
| App Privacy・輸出コンプライアンス・年齢制限の確認 | **人** | 申告なので Claude は回答しない |
| **§ 3 の空欄が 0 件であることを確かめる** | Claude | 下のコマンドが `ok: ... (§ 3 の空欄 0 件 ...)` と出す。`warn:` で空欄が出たら「審査へ提出」に進まず、その項目を人に見せる (#290) |
| 「審査用に追加」→「審査へ提出」 | **人** (チャットでの依頼があれば Claude) | |

提出前の空欄チェック (`### 提出` より前の § 3 で、未チェックの項目と空の証拠欄を、ファイルの行番号つきで出す):

```bash
/bin/bash scripts/release-doc-check.sh docs/releases/RELEASE_v1.1.7.md
```

同じ script を CI (`release-doc-check.yml`) が手順書を変える PR で流す。「### 提出」が `[x]` なのに空欄がある PR は失敗する (#306)。ただし CI が止められるのは提出を**記録する** PR で、提出そのものではない。提出の前に止めるのは、上の表のこの手順。

### 1.1 スクリーンショット

変更しない。ASC の画像は「デザイン画像」で、ホーム・記録・設定の初期表示。1.1.7 の作成後、必須の枠 (Dynamic Island 搭載・中型) は「スクリーンショット数 0／10」で、別の枠のデザイン画像 4 枚を流用して表示している (ja / en とも、2026-11-23 に確認)。今回の変更のうち、おまけ・英語の翻訳・削除の確認文は初期表示には出ない。#295 (記録画面のカードで件数をコインと同じ行に置く) は記録済みの件数があるときだけ見た目が変わり、ASC のデザイン画像にその表示が写っているかは**未確認** (画像を目視していない。PR #330 の claude-review の指摘)。en の画像を en 専用にするのは #231 で別に扱う

### 1.2 変更しない項目

アプリ名・サブタイトル・説明文・キーワード・プロモーションテキスト・サポート URL・価格・配信地域・スクリーンショット (ja / en とも)

> 新バージョンを作るとプロモーションテキストが ja / en とも空になることがある (v1.1.5・v1.1.6 で発生)。dry-run で空なら前の版の値を入れ直す。

### 1.3 dry-run の結果 (2026-11-23 20:40 頃、書き込み 0 件)

ASC の表示は日本語。読んだ場所: 配信タブ (`…/version/deliverable`)・アプリ情報の年齢制限ウィザード (「表示」で開いてキャンセル)・アプリのプライバシー・TestFlight・Xcode Cloud のビルド一覧。

| 項目 | ロケール | ASC 現在値 | リポ値 | 分類 | 入力元 |
| --- | --- | --- | --- | --- | --- |
| バージョン | - | 1.1.6 配信準備完了 (1.1.7 は無い) | 1.1.7 | create-version | pbxproj `MARKETING_VERSION` |
| ビルド | - | (バージョン未作成) | build 153 (1.1.7、提出準備完了、`9ccacb4`) | update | TestFlight / Xcode Cloud |
| What's New | ja / en | 1.1.6 の文面 (ja 258 字 / en 447 字) | § 2.1 / § 2.3 | update | この手順書 |
| 審査ノート | - | (未読。バージョン作成後に読む) | § 2.2 | update | この手順書 |
| プロモーションテキスト | ja / en | 1.1.6: ja 56 字「お手伝いに絵文字アイコンを付けて、記録をもっと楽しく。…」/ en 132 字「Give each chore its own emoji …」 | 前の版の値 | 作成後に空なら update | 前の版の ASC 値 |
| App Review の連絡先 | - | (公開中の画面では空に見える。作成後に読む) | - | 作成後に空なら **人** | 個人情報 |
| 年齢制限「広告」 | - | はい (`advertising: true`) | はい | unchanged | #86 |
| 年齢制限 未回答 3 問 | - | ステップ 1「ソーシャルメディア」「13 歳未満のユーザに対するソーシャルメディアの利用不可」/ ステップ 2「出会い系と恋愛系」 | - | **人の判断 (法的申告)** | 回答の入力は create-version の後 (今は閲覧専用)。書き込みの直前にステップ 1 に「位置情報を共有」が増え、4 問になった |
| アプリのプライバシー | - | 公開済み (6 か月前)、エラー表示なし | - | unchanged | - |

- 年齢制限のページには「位置情報の共有と出会い系の回答を更新。新しいアプリを提出する場合や、そのセクションの他の回答を更新する場合を除き、2027年1月15日まで回答は必須ではありません」の帯がある。未回答のまま「審査用に追加」で止まるかは未確認 (他アプリでは「13 歳未満…」の未回答で止まった例がある。`asc-submission-prep` の LeafTimer 1.6.2)
- リリースの設定 (読んだだけで変えていない): 「App Review 完了後に自動でリリース」(`AFTER_APPROVAL`)、段階的リリースは使わない (`UNAVAILABLE`)
- 中国本土の「セキュリティアセスメント」「AIGC 申告」の帯もある (既存アプリは 2027-01-31 まで)。今回の提出には関係しない

### 1.4 提出前に確かめたこと (2026-11-23)

- **#327 を幅の狭い端末で**: iPhone SE (第 3 世代、iOS 26.5、幅 375pt) で `9ccacb4` を撮影 (`--locale both`)。verify-18 で ja「下の子の面倒を見る」は 1 行、en「Look after / younger sibling」は 2 行で全文が読める。en で隣のカードと高さが揃わないのは Pro Max と同じ (#329)
- **最新 OS での起動**: `9ccacb4` を手元の Xcode 26.6 で作った Debug ビルドで、iPhone 17 Pro / iPad Pro 13-inch (M5) の **iOS 26.5** で起動できた (iPhone はホーム、iPad はチュートリアル 1 ページ目が表示)。build 153 は **Xcode 27.2 (iOS 27 SDK)** で作られており、**iOS 27 での起動は未確認** (手元に iOS 27 のランタイムが無い)。アプリは SwiftUI の `@main App` + `UIApplicationSceneManifest_Generation = YES` で UIScene のライフサイクルを使っているため、LeafTimer 1.6.2 の却下 (UIScene 未対応で起動直後にクラッシュ) と同じ形は起きにくいと考える (推測)。**オーナーの判断 (2026-11-23、閉じた質問): iOS 27 での起動は未確認のまま出す**
- **App Privacy・輸出コンプライアンスに関わる差分** (`git diff v1.1.6 9ccacb4`): Info.plist は `UILaunchScreen` (起動画面の背景色、#151) の追加だけ。SDK・パッケージ・プライバシーマニフェスト・entitlements の変更 0 件。`ITSAppUsesNonExemptEncryption = NO` は変わらない

## 2. 文言ドラフト

### 2.1 このバージョンの新機能 (What's New) — ja

> 対象は 1.1.6 (公開中) → 1.1.7 の差分。
>
> ⚠️ **ja でも絵文字は使えない** (2026-09-27 実測)。見出しは【】で表す。

```text
バージョン 1.1.7 では、お小遣いを渡すときに「おまけ」を付けられるようになりました

【新しくなったところ】
・月のまとめからお小遣いを支払うときに、おまけの額と褒め言葉のスタンプを付けられるようにしました。渡した瞬間にスタンプとおまけの額が大きく表示され、あとから月のまとめで見返せます

【改善】
・ホームの「今月のコイン」を、今月がんばって稼いだコインの数にしました
・連続記録の日数を、月や年をまたいでも数え続けるようにしました
・英語表示で、履歴・月のまとめ・チュートリアル・子どもの登録画面などに日本語が残っていたところを翻訳しました
・英語表示のチュートリアルで、お手伝いの名前が途中で切れないようにしました
・子どもやお手伝いを削除するときの確認で、これまでの記録も一緒に消えることを件数でお知らせするようにしました
・記録画面のお手伝いカードで、記録済みの件数とコインを同じ行にそろえました
・起動画面の色をそろえ、「視差効果を減らす」の設定ではアニメーションを控えめにしました

引き続きおてつだいコインを楽しんでお使いください！
```

### 2.2 審査ノート (Review Notes)

```text
v1.1.7 の主な変更点 (公開中の v1.1.6 からの差分):
- 月のまとめの支払いに、任意の「おまけ」(額と褒め言葉スタンプ) を付けられる機能を追加。おまけを付けない支払いは従来どおりボタン 1 回
- ホームの「今月のコイン」と連続記録日数の計算を修正
- 英語表示の翻訳漏れの修正 (履歴・月のまとめ・チュートリアル・子どもの登録)
- 子ども・お手伝いを削除するときの確認文の修正

To try the new bonus feature: add a child, record a chore on the Record tab, then select the child on the Home screen, tap "Monthly Summary", and choose "Pay with a bonus".

This app does not require sign-in. No children are pre-registered (default chores are); please add a child from the Home screen or the Settings tab to try recording chores.
If you would like to verify the English localization, please run the app with the system language set to English.
```

### 2.3 What's New (en)

> ⚠️ **plain text only, no emojis** (#85)。

```text
Version 1.1.7 lets you add a bonus when you hand over allowance.

New
- When paying allowance from the monthly summary, you can add a bonus amount and a praise stamp. The stamp and bonus are shown in a big way at the moment of payment, and you can look back at them in the monthly summary.

Improvements
- "This Month's Coins" on the Home screen now shows the coins earned this month.
- The streak now keeps counting across months and years.
- Translated the remaining Japanese text in English mode, including history, the monthly summary, the tutorial, and the child registration screen.
- In the English tutorial, chore names are no longer cut off.
- When deleting a child or a chore, the confirmation now tells you how many past records will also be deleted.
- On the recording screen, the recorded count now sits on the same line as the coins.
- The launch screen colors are now consistent, and animations are reduced when Reduce Motion is on.

Thank you for using Otetsudai Coin!
```

## 3. 提出前チェックリスト

> 各項目は「担当・取り方・証拠」の 3 点で書く。証拠を書いてから `- [x]` にする。v1.1.3〜v1.1.6 の 4 版で、「`release-version-bump-check.yml` が green」「ユニットテストが green」「ja / en で起動」のどれかが未チェックのまま提出された (ja / en は 4 版連続。#290)。
> 提出の直前に、§ 1 の作業表にあるコマンド (`scripts/release-doc-check.sh`) を流し、§ 3 の空欄が 0 件であることを確かめる。やらずに提出する項目は、チェックを付けずに項目の行へ `未実施: <理由>` と書く。

### コード / プロジェクト

- [x] `MARKETING_VERSION` = `1.1.7` (公開中・基準タグより高い。pbxproj 6 箇所すべて) ← ITMS-90186 / 90062 対策
  - 担当: Claude
  - 取り方: `/bin/bash scripts/release-status.sh` と `grep -c 'MARKETING_VERSION = 1.1.7;' app/OtetsudaiCoin.xcodeproj/project.pbxproj`
  - 証拠: 2026-11-23、main `9ccacb4`。grep で 6 件。`release-status.sh` で公開中 1.1.6 (JP / US)・最新タグ v1.1.6 (一致)。1.1.7 > 1.1.6
- [x] `CURRENT_PROJECT_VERSION` が TestFlight の最新ビルド以上 ← ITMS-90478 対策
  - 担当: Claude
  - 取り方: pbxproj の値と、TestFlight (ASC) の最新ビルド番号を並べる。Xcode Cloud が採番するので pbxproj は下限
  - 証拠: 2026-11-23 20:40 頃、pbxproj は 141 (6 箇所)。TestFlight の 1.1.7 の最新は build 153 (Xcode Cloud が採番、提出準備完了)。提出するのも 153
- [x] `release-version-bump-check.yml` が green
  - 担当: Claude
  - 取り方: bump PR の `gh pr checks 287` で `Verify version bump` が pass。短時間の pass は skip のことがあるので、`gh run view {run id} --log | grep -E 'HEAD :|BASE :|check passed'` で比較の行まで写す
  - 証拠: run 42341024323 (PR #287) で `HEAD : MARKETING_VERSION=1.1.7 CURRENT_PROJECT_VERSION=141` / `BASE : MARKETING_VERSION=1.1.5 CURRENT_PROJECT_VERSION=124` / `Version bump check passed`。BASE が 1.1.5 なのは、PR #287 が v1.1.6 のタグより前だったため。公開中 1.1.6 より高いことは上の項目で確認
- [x] ビルド元の commit でユニットテストが green
  - 担当: Claude (この workflow はユニットテストを流さないので、ローカルで流す)
  - 取り方: 提出する build のビルド元 commit で `xcodebuild test ... > "$LOG" 2>&1; grep -E -A6 '\*\* TEST|Failing tests:' "$LOG"` (skill `running-xcodebuild-tests-and-date-fixtures` の形)
  - 証拠: 2026-11-23 20:2x、main `9ccacb4` (#328 の merge)、iPhone 17 Pro (Simulator)、直列・`-testLanguage ja`。`** TEST SUCCEEDED **`、xcresult summary で 655/655 passed。**提出するビルドのビルド元が `9ccacb4` 以外になったら取り直す** (`app/` が同じなら、この結果をそのまま使える)
- [x] ja / en 両方のロケールで起動する
  - 担当: Claude (Simulator。`ios-simulator-locale-testing` skill で `-AppleLanguages` を起動ごとに切り替える)
  - 取り方: ビルド元 commit を ja / en で起動し、各ロケールで最初に見えた画面のスクショを Read で目視する。証拠には日付・端末・commit と、各ロケールで見えた文言を書く (例「ja: ホームに『おてつだいコイン』／en: ホームに『Otetsudai Coin』」)
  - 証拠: 2026-11-23 20:31、iPhone 17 Pro (Simulator)、main `9ccacb4` の Debug ビルドを `-AppleLanguages '(ja)' -AppleLocale ja_JP` / `'(en)' en_US` で起動。最初に見えたのはチュートリアルの 1 ページ目で、ja は「次へ」「チュートリアルをスキップ」「統計で進捗をチェック」、en は「Next」「Skip Tutorial」「Track progress with stats」。両方とも、同じ Simulator に入っている別のアプリ (ShiritoriApp) の音声認識の許可ダイアログが手前に重なっていた (OtetsudaiCoin のものではないので触っていない)。**提出するビルドのビルド元が `9ccacb4` 以外になったら取り直す**

### App Store Connect

- [x] `asc-submission-prep` の dry-run 差分表を確認し、一括 OK (人)
  - 証拠: 2026-11-23、オーナーがチャットの閉じた質問で「差分表のとおり書き込む」を選んだ (§ 1.3 の表)
- [x] バージョン `1.1.7` を作成、ビルドを紐付け (build 153)
  - 証拠: 2026-11-23 20:5x、「新規バージョン」で 1.1.7 を作成し、サイドバーに「1.1.7 提出準備中」を確認。ビルド選択のダイアログで「153 1.1.7」の行だけを選んで保存し、再読み込みしたビルド欄に「153 / 1.1.7」を確認。輸出コンプライアンスなどの質問ダイアログは出なかった
- [x] 審査ノート (§ 2.2) を入力し、再読み込みして全文一致を確認
  - 証拠: 再読み込み後の `[name=notes]` が 661 字で、SHA-256 (先頭 16 桁 `68c3d11e376eca0a`) が § 2.2 と一致。道順の「Monthly Summary」「Pay with a bonus」は catalog の en の訳と一致 (最初に書いた 651 字の版は道順にボタン名が無く、確かめた後に書き直した)
- [x] プロモーションテキストが空なら前の版の値を入れ直し、再読み込みして全文一致を確認
  - 証拠: 1.1.7 の作成後も ja 56 字 / en 132 字で 1.1.6 の値が引き継がれていた (空ではなかったので書き込んでいない)
- [x] What's New (ja § 2.1 / en § 2.3) を入力し、再読み込みして全文一致を確認 (「無効な文字」エラーなし)
  - 証拠: 保存時にエラー表示なし。再読み込み後、ja 478 字 (SHA-256 `069a08fe2027490c`)・en 984 字 (`b73dea0d3767312c`) が § 2.1 / § 2.3 と一致。en は最初 "Coins this month" と書いたが、画面の文言 "This Month's Coins" (catalog「今月のコイン」の en) に合わせて書き直した。ロケール名 (「日本語」「英語（アメリカ）」) を確かめてから入力・読み取りした
- [x] 年齢制限: 「広告」=「はい」(人)
  - 証拠: ウィザードで `advertising: true` を確認。未回答だった 4 問 (ソーシャルメディア・13 歳未満のユーザに対するソーシャルメディアの利用不可・位置情報を共有・出会い系と恋愛系) は、オーナーの判断 (閉じた質問で「いいえ」) どおり Claude が「いいえ」を入力して保存。再読み込みしたウィザードで 4 問とも `false`、7 ステップで未回答 0 件。「位置情報を共有」は dry-run では見えず、書き込みの直前に現れた
- [x] App Privacy・輸出コンプライアンスを確認 (人)
  - 証拠: 2026-11-23、オーナーが § 1.4 の差分 (関係する変更 0 件) を見て、閉じた質問で「1.1.6 の申告のままでよい」を選んだ。Claude が読んだもの: アプリのプライバシーは「6か月前に公開済み」でエラー表示なし。build 153 の紐付けで輸出コンプライアンスの質問は出なかった。内容が今も正しいか (データの収集・暗号化の申告) は人の確認待ち

### 提出

- [x] 「審査用に追加」→「審査へ提出」(2026-11-23 21:45、オーナーのチャットでの依頼「審査出して」を受けて Claude が操作。提出物の下書きは「iOSアプリ1.1.7 / 1.1.7 (153)」の 1 件、質問ダイアログなし、「1項目が提出されました」。21:46 に再読み込みしたサイドバーで「1.1.7 審査待ち」を確認。押す前に `release-doc-check.sh` で § 3 の空欄 0 件を確認)

## 4. 完了後タスク

次の 2 つは **bump PR の merge → タグの push** の順で行う (v1.1.5 手順書 § 4 / PR #273)。

- [x] **承認されたら**、次の version への bump PR を他の PR より先に merge する (Xcode Cloud の train closed 対策、#235) ※ 2026-11-29、PR #335 (1.1.8 / build 154) を 02:46Z に merge (`a4d199a`)。CI の `Verify version bump` は `HEAD : MARKETING_VERSION=1.1.8 CURRENT_PROJECT_VERSION=154` / `BASE : MARKETING_VERSION=1.1.6 CURRENT_PROJECT_VERSION=136` / `Version bump check passed`。公開から 5 日遅れ。その間に main へ merge した PR は 0 件。build 154 は「TestFlight の最新は 153 (11-23 に確認)、その後は docs だけの #330 で、Xcode Cloud は `app/` の変更でしか開始しない (#238)」からの推定で、ASC の画面では確かめていない
- [x] bump PR の merge 後すぐ `git tag -a v1.1.7 -m "v1.1.7" 9ccacb4 && git push origin v1.1.7` (承認前にタグを打たない) ※ 2026-11-29、push 済み。`git rev-parse v1.1.7^{commit}` = `9ccacb4`
- [x] 公開後に `scripts/release-status.sh` で 1.1.7 を実測する ※ 2026-11-29、公開中 1.1.7 (JP / US とも 2026-11-24)。タグ v1.1.7 と一致、GitHub Release あり、判定 ok
- [x] GitHub Release を作成 (§ 2.1 / § 2.3) ※ 2026-11-29、https://github.com/es0612/OtetsudaiCoin/releases/tag/v1.1.7 。本文は § 2.1 / § 2.3 のコードブロックの中身と「App Store build 153 (source: 9ccacb4)」
- [x] `release-retrospective` skill で振り返り ※ 2026-11-29、§ 5

## 5. 振り返り (Retrospective)

> 2026-11-29 に `release-retrospective` skill で記入。対象は公開中だった 1.1.6 → 1.1.7 の期間 (`v1.1.6..v1.1.7`、29 コミット) と、公開後の後片付け (#331・#335・#338)。
> 学びを skill・CLAUDE.md に移す PR が 5 本 (#296・#299・#300・#320・#324) あり、PR ごとの学びはそこで記録済み。ここではサイクル全体で見えたことだけを書く。
> ステータス: 公開は **done** (JP / US とも iTunes Lookup で 1.1.7、`currentVersionReleaseDate` は 2026-11-23T22:34:11Z)。

### 数字で見るこのサイクル

| 指標 | 値 |
| --- | --- |
| 前回の公開 → 今回の公開 | 2026-10-26 → 2026-11-24 (**29 日**。1.1.6 のサイクルは 7 日) |
| 出した変更 | feat **1** / fix **9** のコミット (ほかに docs 11・chore 4・ci 2・test 1・refactor 1) |
| 提出 → 公開 | 2026-11-23 21:45 JST → 11-24 07:34 JST (約 10 時間、却下なし) |
| 公開 → 後片付け (bump・タグ・Release) | 2026-11-24 → 2026-11-29 (**5 日**。1.1.6 は 12 日。その間に main へ merge した PR は 0 件だったので、却下メールは出ていない) |
| CLAUDE.md のサイズ (1.1.6 の振り返り時 → 現在) | 160 行 / 72.6 KB → **147 行 / 57.4 KB**。#296 で 2 節を project skill へ移した (#233 の 1 歩目)。このサイクルの追記は #300 の 1 本 |

### 良かった点

- **§ 3 の未チェックが 4 版ぶりに 0 件になった**: 「担当・取り方・証拠」の形 (#293) と、空欄を CI で止める Release Doc Check (#307) が効いた。「ja / en で起動」は v1.1.3〜v1.1.6 の 4 版連続で未チェックだったが、今回は証拠つきで埋まった。v1.1.6 の宿題 #290 は done
- **GitHub Release の抜けを `release-status.sh` が拾った**: v1.1.6 の振り返りで足した 1 行 (#291) が、11-29 のトリアージで「v1.1.7 ⚠ なし」を出し、同じ日に作れた (1.1.5 は 19 日抜けていた)
- **レビューが、テストでは出ない欠陥を出し続けた**: #279 は入場アニメーションの開始値が描画されない不具合をタスクのレビューが、#311 は「未来日の記録が 1 件あると連続記録が 0 になる」不具合を最終レビューが見つけた (どちらも unit テストは green だった)。11-29 の #333 も、独立したレビューが同じ原因の別の箇所 (タスクの並べ替え) を見つけた
- **unit テストが PR ごとに回るようになった**: #304 で GitHub Actions に unit テストを足し、#313 の固定時間の待ち (CI の遅い runner で落ちた) は #322 で条件待ちに直し、#325 の Test Wait Check で再発を止めた

### 詰まった点 / 失敗

- **公開後の後片付けが、3 版続けて遅れた**: 1.1.5 (Release が 19 日なし)・1.1.6 (12 日)・1.1.7 (5 日)。どれも次のトリアージで初めて気づいた。Train Open Check は最新の `v*` タグと比べるが、タグは bump の後に打つので、「公開された・タグなし・bump なし」の間は比べる相手がない。11-29 に App Store を直接見る Published Version Check を足した (#338)
- **29 日・10 件を 1 回で出した**: 1.1.6 の「7 日・4 件」から戻った。テーマは「おまけ (#279)」と「英語表示の仕上げ (#301・#308)」の 2 つで、おまけは 11-08 に merge したのに 16 日待った。英語の仕上げを待たずにおまけだけ先に出すかを検討した記録は、この手順書と #279 には無い (ほかの場所は探していない)
- **保存の時刻と絞り込みの時刻の食い違いが、2 回別の形で出た**: 記録は「その日の 12:00」で保存し、画面は「今の時刻」で切る。#311 では未来の日の記録で連続が 0 になり、11-29 の #333 では午前中に今日の記録が履歴に出なかった。タスクの並べ替え (`TaskManagementViewModel.swift:188`) にも同じずれが残っている

### 想定外の発見

- **年齢制限の未回答を、dry-run で 1 問少なく数えた**: ウィザードを開いた直後はラジオの描画が終わっておらず、「位置情報を共有」が後から出た。書き込みの直前に追加の質問が要った (未回答は最終的に 4 問。オーナーの判断で「いいえ」)。提出の日に `asc-submission-prep` の Common Mistakes へ記録済み (「ダイアログを開いたら 2〜3 秒待ち、組の数が 2 回続けて同じになってから数える」)
- **提出したビルドは手元より新しい Xcode で作られていた**: build 153 は Xcode Cloud の **Xcode 27.2 (iOS 27 SDK)** で Archive された (手元は 26.6)。iOS 27 での起動は未確認のまま、オーナーの判断で出した
- **自動レビューの「macOS の `sort` に `-V` がない」は、この環境では当てはまらなかった**: macOS 26.5 の `/usr/bin/sort` (2.3-Apple) は `-V` を受け付ける (#338 で実測)

### 未確認事項

- iOS 27 での起動 (build 153 は iOS 27 SDK で作られている)。手元に iOS 27 のランタイムが無い
- Published Version Check の定期実行が、毎朝 6:17 JST 前後に動くこと (初回は 2026-11-30)
- #279 の受け入れ (配信後 1 か月、オーナーの家庭で「払った額 + おまけ」と実際に渡した額が一致するか)。12-24 ごろ判定

### 次サイクルへの遺産 (Action items)

| 学び | 行き先 | 状態 |
| --- | --- | --- |
| § 3 の未チェックが続いた | 手順書テンプレ (#293) + Release Doc Check (#307) | done (今回 0 件) |
| GitHub Release の抜けを拾う | `release-status.sh` (#291) | done (11-29 に拾えた) |
| 公開後の後片付けが 3 版続けて遅れた | Published Version Check (#338、#306 候補 #9) | validating (物差し: 1.1.8 の公開から bump の merge まで 1 日以内) |
| 計算に渡す入力の範囲を広げるときは、旧実装の暗黙の前提を書き出す | #233 のコメント (2026-11-29) | done (記録のみ) |
| 保存の時刻 (12:00) と絞り込みの時刻 (今) の食い違い | #333 は PR #337 で直した。タスクの並べ替えは Issue #339 | idea (#339) |
| 年齢制限の未回答を dry-run で少なく数えた | `asc-submission-prep` の Common Mistakes (2026-11-23 に記録済み) | done |
| 利用者に見えるテーマが 1 つ merge されたら、その版を出す (2026-11-29 オーナー判断) | `.kiro/steering/issue-triage-rules.md` のリリースバージョン規約 | validating (物差し: 次の版で、テーマの merge から公開までの日数。1.1.7 のおまけは 16 日) |
