# v1.1.11 リリース手順書

ステータス: **公開済み** (2026-12-29 15:42 JST に build 168 で審査へ提出し、2026-12-30 03:38 JST に公開。§ 4 はタグ・GitHub Release・振り返りが残り)

このドキュメントは v1.1.11 を App Store Connect (ASC) へ提出するための手順書です。ASC への入力は `asc-submission-prep` skill (Chrome 経路) で行い、「審査へ提出」は人が押すか、人のチャット・決定カードでの依頼を受けて Claude が押します。

## 0. 前提条件

- ASC で公開中: **1.1.10** (2026-12-19 公開、JP / US)。2026-12-29 に `scripts/release-status.sh` で実測。前回公開から 10 日
- 基準タグ: `v1.1.10` (最新タグと一致)
- Marketing Version: **1.1.11** (#374 で bump 済み)
- Build Number: pbxproj は **166** (Xcode Cloud の採番の下限)。提出するのは **build 168** (Xcode Cloud、`7e83bc4` (#383 の merge commit) から。Xcode 27.3)
- ASC Age Rating で「広告」=「はい」(#86、AdMob 統合済みのため必須)
- 今回のテーマ: コインの数 (単価) を変えても、過去の月の額と支払い済みの状態が変わらないようにする (#310 の案 (b))
- 2026-12-29、shinya が TestFlight の build 168 を触り、決定カードで「両方よかった」(おてつだいコイン 168 とひらがな 99) と回答

> 着手前に公開中の version を実測する (CLAUDE.md「公開中の version を実測」ルール):
>
> ```bash
> /bin/bash scripts/release-status.sh
> ```

### 1.1.10 (build 165 = `6c38964`) からの変更

| PR | issue | 内容 |
| --- | --- | --- |
| #383 | #310 | 記録に、記録した時の単価を残す。単価を変えても過去の月の額・支払い済みの状態が変わらない。Core Data はモデル 6 (軽量マイグレーション)。**すでに変わってしまった額は元に戻らない** |
| #377 | #366 | 設定で単価・名前・アイコンだけを変えたとき、記録画面の一覧にも伝える |
| #379 | #366 | 読み直し中・保存中は「記録する」を押せなくする。まとめて記録するときの失敗の理由を伝える |
| #375 | #333 | 履歴の行から、いつも「12:00」になる時刻の表示を外す |

利用者に見えないので表に入れないもの: #374 の bump・#376・#380〜#382 (docs / CI)。入れないもの: #310 の案 (c) (削除をアーカイブにする)。

## 1. App Store Connect での作業 (`asc-submission-prep`)

| 手順 | 担当 | 備考 |
| --- | --- | --- |
| dry-run で差分表を作る | Claude | 書き込み 0 件 |
| 差分表の一括 OK | 人 | 表に無い書き込みはしない |
| バージョン `1.1.11` の作成 | Claude (OK 後) | 作成したバージョンは消せない |
| What's New (ja / en) の入力 | Claude (OK 後) | § 2 の文面 |
| ビルドの紐付け | Claude (OK 後) | バージョン 1.1.11・build 168 |
| App Privacy・輸出コンプライアンス・年齢制限の確認 | **人** | 申告なので Claude は回答しない |
| **§ 3 の空欄が 0 件であることを確かめる** | Claude | 下のコマンドが `ok: ... (§ 3 の空欄 0 件 ...)` と出す。`warn:` で空欄が出たら「審査へ提出」に進まず、その項目を人に見せる (#290) |
| 「審査用に追加」→「審査へ提出」 | **人** (依頼があれば Claude) | |

```bash
/bin/bash scripts/release-doc-check.sh docs/releases/RELEASE_v1.1.11.md
```

### 1.1 スクリーンショット

変更しない。ストアの画像に出ている画面 (ホーム・記録・設定) の見た目は変えていない。履歴の行の時刻を外したが、履歴の画面はストアの画像に入っていない (`docs/screenshots/asc/` は 3 タブだけ)。

### 1.2 変更しない項目

アプリ名・サブタイトル・説明文・キーワード・プロモーションテキスト・サポート URL・価格・配信地域・スクリーンショット・リリース方法 (承認後に自動でリリース)。

> 新バージョンを作るとプロモーションテキストが ja / en とも空になることがある (v1.1.5・v1.1.6 で発生)。作成後に空なら前の版の値を入れ直す。

### 1.3 dry-run の結果 (2026-12-29、書き込み 0 件)

| 項目 | ロケール | ASC 現在値 | リポ値 | 分類 | 入力元 |
| --- | --- | --- | --- | --- | --- |
| バージョン | - | 1.1.10 (配信準備完了) のみ。1.1.11 なし | 1.1.11 | create-version | pbxproj `MARKETING_VERSION` |
| ビルド | - | (1.1.11 が無いので未紐付け) | build 168 (`7e83bc4`、提出準備完了、期限まで 90 日。Archive - iOS・ポストアクション「TestFlight 内部テスト - iOS」とも成功) | update | TestFlight / Xcode Cloud |
| What's New | ja / en | 1.1.10 の文 (ja 174 字。en は未読) | § 2.1 / § 2.3 | update | この手順書 |
| 審査ノート | - | 1.1.10 の文 (630 字) | § 2.2 | update | この手順書 |
| プロモーションテキスト | ja / en | ja 56 字 (en は未読) | 前の版の値 | 作成後に空なら update | 前の版の ASC 値 |
| 連絡先 | - | 名・姓・電話・メールとも入っている | - | 作成後に空なら人が入力 | - |
| 年齢制限「広告」 | - | 7 ステップとも未回答 0 件・広告 = はい (「表示」で開き、キャンセルで閉じた) | はい | unchanged (作成後に再確認) | #86 |
| App プライバシー | - | エラー表示なし。「デバイス ID・ユーザに関連付けない・サードパーティ広告」の 1 種類 | 変えない | unchanged (集めるデータは増えていない。単価は端末の中だけ) | - |

## 2. 文言ドラフト

### 2.1 このバージョンの新機能 (What's New) — ja

> 対象は 1.1.10 (公開中) → 1.1.11 の差分。
>
> ⚠️ **ja でも絵文字は使えない** (2026-09-27 実測)。見出しは【】で表す。

```text
バージョン 1.1.11 では、お手伝いのコインの数を変えても、過去の月の金額が変わらないようにしました

【改善】
・お手伝いのコインの数を変えても、過去の月の金額や「支払い済み」の状態が変わらないようにしました（これまでの版ですでに変わった金額は、元に戻りません）
・設定で変えたコインの数や名前が、記録画面の一覧にも出るようにしました
・記録の保存中に「記録する」を続けて押せないようにしました
・まとめて記録できなかったとき、その理由が分かるようにしました
・履歴に出ていた、いつも12:00になる時刻を外しました

引き続きおてつだいコインを楽しんでお使いください！
```

### 2.2 審査ノート (Review Notes)

```text
v1.1.11 の主な変更点 (公開中の v1.1.10 からの差分):
- Changing a chore's coin value no longer changes the amounts or the paid status of past months. Each record now keeps the coin value it was recorded with.
- Changes to a chore's coin value or name in Settings now appear in the list on the Record screen.
- The Record button is disabled while a record is being saved, and bulk recording now explains why a chore could not be recorded.
- The time label (always 12:00) was removed from the History rows.

This app does not require sign-in. No children are pre-registered (default chores are); please add a child from the Home screen or the Settings tab to try recording chores.
If you would like to verify the English localization, please run the app with the system language set to English.
```

### 2.3 What's New (en)

> ⚠️ **plain text only, no emojis** (#85)。

```text
Version 1.1.11 keeps past months' amounts unchanged when you edit a chore's coin value.

Improvements
- Changing a chore's coin value no longer changes the amounts or the paid status of past months. Amounts that already changed in earlier versions are not restored.
- Coin values and names you change in Settings now appear in the list on the Record screen.
- The Record button can no longer be tapped again while a record is being saved.
- When chores can't be recorded in bulk, the app now tells you why.
- Removed the time in History that always showed 12:00.

Thank you for using Otetsudai Coin!
```

## 3. 提出前チェックリスト

> 各項目は「担当・取り方・証拠」の 3 点で書く。証拠を書いてから `- [x]` にする。やらずに提出する項目は、チェックを付けずに項目の行へ `未実施: <理由>` と書く。

### コード / プロジェクト

- [x] `MARKETING_VERSION` = `1.1.11` (公開中・基準タグより高い。pbxproj 6 箇所すべて) ← ITMS-90186 / 90062 対策
  - 担当: Claude
  - 取り方: `/bin/bash scripts/release-status.sh` と `grep -c 'MARKETING_VERSION = 1.1.11;' app/OtetsudaiCoin.xcodeproj/project.pbxproj`
  - 証拠: 2026-12-29、公開中 1.1.10 (JP / US 2026-12-19)、基準タグ v1.1.10。`grep -c` は 6
- [x] `CURRENT_PROJECT_VERSION` が TestFlight の最新ビルド以上 ← ITMS-90478 対策
  - 担当: Claude
  - 取り方: pbxproj の値と、TestFlight (ASC) の最新ビルド番号を並べる。Xcode Cloud が採番するので pbxproj は下限
  - 証拠: 2026-12-29、pbxproj 166、TestFlight の 1.1.11 の最新は build 168 (提出に使う)
- [x] `release-version-bump-check.yml` が green
  - 担当: Claude
  - 取り方: bump PR #374 の `Verify version bump` のログで比較の行まで写す
  - 証拠: 2026-12-29 に読んだ run 50404217254: `HEAD : MARKETING_VERSION=1.1.11 CURRENT_PROJECT_VERSION=166` / `BASE : MARKETING_VERSION=1.1.9 CURRENT_PROJECT_VERSION=160` / `Version bump check passed` (BASE が 1.1.9 なのは、bump の時点で v1.1.10 タグがまだ無かったため。1.1.11 は公開中の 1.1.10 より高い)
- [x] ビルド元の commit でユニットテストが green
  - 担当: Claude
  - 取り方: GitHub の Mac で流した `Unit Tests` のログの集計行を読む
  - 証拠: PR #383 の `c2a2235` で run 52352111212 (2026-12-28 UTC): `** TEST SUCCEEDED **`、`result=Passed passed=725 failed=0 skipped=0`。ビルド元の `7e83bc4` とは中身が同じ (`git diff c2a2235 7e83bc4` が空)
- [x] 1.1.10 から上書きして、記録・額・支払いが残る (#310)
  - 担当: Claude (Simulator)
  - 取り方: 公開版 1.1.10 に記録と支払いを入れ、この版で上書きして比べる
  - 証拠: #310 の 2026-12-29 のコメント。上書きの前後で記録・額・支払いは同じ。単価を 10 → 20 に変えても過去の月の額は変わらず、支払い済みの月が未払いに戻らない。変えた後の新しい記録だけ 20。1.1.9 以前からの上書きは未確認
- [x] ja / en 両方のロケールで起動する
  - 担当: Claude (Simulator。iPhone と iPad)
  - 取り方: ビルド元 commit を ja / en で起動し、各ロケールで最初に見えた画面のスクショを Read で目視する
  - 証拠: 2026-12-29、`7e83bc4` を Mac の Xcode 27.2 (27B52) の Release でビルドし、iOS 27.2 の Simulator (iPhone 17・iPad Pro 13-inch (M5)) で 4 通りとも起動。初回: ja「おてつだいコインへようこそ！」／en「Welcome to OtetsudaiCoin!」。チュートリアル完了後のホーム: ja「お子様を登録してください」／en「Please register a child」。.ips は 0 件。手元のビルドで、build 168 の実物 (Xcode 27.3 製) ではない

### App Store Connect

- [x] `asc-submission-prep` の dry-run 差分表を確認し、一括 OK (人) — 2026-12-29 15:28 JST、shinya が決定カードで「入れる（審査にはまだ出さない）」を選択
- [x] バージョン `1.1.11` を作成、ビルドを紐付け (build 168) — 2026-12-29、再読み込みでビルド欄「168 / 1.1.11」、サイドバー「1.1.11 提出準備中」。輸出コンプライアンスの質問は出なかった
- [x] 審査ノート (§ 2.2) を入力し、再読み込みして全文一致を確認 — 776 字、SHA-256 先頭 a709d567bed64a0b で一致
- [x] プロモーションテキストが空なら前の版の値を入れ直し、再読み込みして全文一致を確認 — 1.1.10 から引き継がれていた (ja 56 字 / en 132 字)。書き込みなし。連絡先も 4 項目とも引き継ぎ
- [x] What's New (ja § 2.1 / en § 2.3) を入力し、再読み込みして全文一致を確認 (「無効な文字」エラーなし) — ja 288 字 (76c130b771870ce8) / en 599 字 (38a54d5a644203ce) で一致。エラーなし
- [x] 年齢制限: 「広告」=「はい」(人) — 2026-12-29、1.1.11 作成後に「編集」で開き、7 ステップとも未回答 0・広告 = はいを読み、キャンセル。「1.1.10 と同じまま」と書いた決定カードで shinya が「審査に出す」を選択 (15:41 JST)
- [x] App Privacy・輸出コンプライアンスを確認 (人) — 同じ決定カードで、プライバシーの申告は 1.1.10 と同じままと確認。輸出コンプライアンスの質問は、紐付けでも提出でも出なかった

### 提出

- [x] 「審査用に追加」→「審査へ提出」(2026-12-29 15:42 JST、shinya の決定カード「審査に出す」を受けて Claude が操作。提出物は「iOSアプリ 1.1.11 / 1.1.11 (168)」の 1 件だけ。質問ダイアログなし。「1項目が提出されました」の後、再読み込みでサイドバーは「1.1.11 審査待ち」「1.1.10 配信準備完了」)

## 4. 完了後タスク

次の 2 つは **bump PR の merge → タグの push** の順で行う (v1.1.5 手順書 § 4 / PR #273)。

- [ ] **承認されたら**、次の version (1.1.12) への bump PR を他の PR より先に merge する (Xcode Cloud の train closed 対策、#235)
- [ ] bump PR の merge 後すぐ `git tag -a v1.1.11 -m "v1.1.11" 7e83bc4 && git push origin v1.1.11` (承認前にタグを打たない。クラウドからはタグの push が拒否されるので Mac から)
- [x] 公開後に `scripts/release-status.sh` で 1.1.11 を実測する — 2026-12-30 08:00 JST、iTunes Lookup で JP / US とも 1.1.11 (2026-12-29T18:38:24Z)
- [ ] GitHub Release を作成 (§ 2.1 / § 2.3)
- [ ] #310 に公開を記録する (案 (c) が残るので close しない)
- [ ] `release-retrospective` skill で振り返り

## 5. 振り返り (Retrospective)

{`release-retrospective` skill で記入}
