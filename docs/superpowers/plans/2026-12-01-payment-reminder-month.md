# 支払いリマインドの月ずれ修正 (#332) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 月初の支払いリマインドに、終わったばかりの月の未払いを入れ、支払い・記録の変更で予約を作り直す。

**Architecture:** 未払いの判定 (`UnpaidAllowanceDetectorService`) は変えず、「どの月を飛ばすか」の基準日を引数で受け取れるようにする。`PaymentReminderNotificationService` は「次に来る 1 日 HH:MM」を予約日にし、その日を基準日として判定する。予約時点でまだ続いている月 (今の月) は額を出さない。支払い・記録・子どもの変更の通知を購読して予約し直す。

**Tech Stack:** Swift / SwiftUI / XCTest / UserNotifications / Combine (`NotificationCenter.publisher`)

**Spec:** issue #332 本文 + 2026-11-30 の確認ページの答え (r1-q3 = `ab`:「今月分も数え、変更時も予約し直す。今月分は額を出さず『11月分がまだ』にする」)

## Global Constraints

- ホームの未払いバナー (`HomeViewModel.swift:193`) の判定は変えない (`detectUnpaidPeriods` の既定の基準日は `Date()` のまま)
- 新しい文言は ja / en とも `app/OtetsudaiCoin/Resources/Localizable.xcstrings` に入れる (`xcstrings-bulk-update` skill)。en に絵文字は足さない
- 合計 (`合計 ¥`) には、続いている月の額を足さない
- xcodebuild は foreground で流し、`** TEST SUCCEEDED **` の文言で判定する (skill `running-xcodebuild-tests-and-date-fixtures`)
- PR は `Refs #332` (実際の通知は月初にしか確かめられない。ステータスは validating)

## Review Focus

1. **service のインスタンスが 2 つ** (`ContentView.swift:47` と `SettingsView.swift:47`): 設定画面でオンにした・時刻を変えた後、ContentView 側の `reschedule()` が古い値で予約を消さず、新しい値で予約する → Task 2 `testRescheduleUsesSettingsChangedByAnotherInstance`
2. **1 日の通知時刻より前に開く** (12/1 8:00、通知 9:00): 今日の 9:00 に予約し、11 月分を額つきで出す (1/1 に飛ばさない) → Task 2 `testOnFirstDayBeforeReminderTimeSchedulesToday`
3. **続いている月の額が漏れる**: 10 月 ¥100・11 月 ¥300 (11/28 に予約) で、本文に ¥300 も ¥400 も「合計」も出ない → Task 2 `testOngoingMonthIsListedWithoutAmount` (書いた後に mutation で FAIL を確かめる)
4. **払った後も払い済みの月の通知が残る** (2 周目): 予約 → 支払い → 通知 → 予約が消える → Task 3 `testPaymentNotificationReschedulesAndDropsPaidMonth`
5. **続けて 2 回変更が来る**: 古い計算の add が新しい予約を上書きしない (前の Task を cancel し、cancel 済みなら add しない) → Task 3 `testSecondChangeCancelsFirstReschedule`

---

### Task 1: 未払いの判定に基準日を渡せるようにする

**Files:**
- Modify: `app/OtetsudaiCoin/Domain/Services/UnpaidAllowanceDetectorService.swift:6-24`
- Test: `app/OtetsudaiCoinTests/Domain/Services/UnpaidAllowanceDetectorServiceTests.swift` (場所は `find app -name "UnpaidAllowanceDetectorServiceTests.swift" -not -path "*build*"` で確かめる)

**Interfaces:**
- Produces: `func detectUnpaidPeriods(childId: UUID, helpRecords: [HelpRecord], payments: [AllowancePayment], tasks: [HelpTask], referenceDate: Date = Date()) -> [UnpaidPeriod]` — `referenceDate` の月だけを飛ばす (今の `currentDate` の役)

- [ ] **Step 1: Write the failing test** `testReferenceDateSkipsOnlyItsOwnMonth`: 日付は固定 (2026-11-15 と 2026-12-15 の記録、coinRate 100、支払いなし)。`referenceDate` = 2026-12-01 09:00 → 結果は 11 月の 1 件だけ (`month == 11, year == 2026, expectedAmount == 100`)
- [ ] **Step 2: Run** `xcodebuild test ... -only-testing:OtetsudaiCoinTests/UnpaidAllowanceDetectorServiceTests` → コンパイルエラー (引数なし) で FAIL
- [ ] **Step 3: Implement** 引数を足し、`currentDate` を `referenceDate` に置き換える
- [ ] **Step 4: Run** 同じテストクラス全体 → `** TEST SUCCEEDED **` (既存テストは既定値で不変)
- [ ] **Step 5: Commit** `fix(#332): 未払いの判定に基準日を渡せるようにする`

### Task 2: 予約日と本文を「次に来る 1 日」基準にし、設定を毎回読む

**Files:**
- Modify: `app/OtetsudaiCoin/Domain/Services/PaymentReminderNotificationService.swift`
- Modify: `app/OtetsudaiCoin/Resources/Localizable.xcstrings` (新しいキー 3 つ)
- Test: `app/OtetsudaiCoinTests/Domain/Services/PaymentReminderNotificationServiceTests.swift`

**Interfaces:**
- Consumes: Task 1 の `referenceDate:`
- Produces:
  - init に `now: @escaping () -> Date = { Date() }` を最後の引数で足す (既存の呼び出し 2 か所はそのまま)
  - `isEnabled` / `reminderHour` / `reminderMinute` は UserDefaults を毎回読み書きする computed property (未保存の時刻は 9:00)
  - `func nextReminderDate(after now: Date) -> Date` (internal): `now` より後で最初に来る「1 日 reminderHour:reminderMinute」

本文の規則 (`ongoing` = 予約した時点の `now` と同じ年月の未払い):

| 未払い | 本文のキー |
| --- | --- |
| 1 件・ongoing でない | 今のまま `%1$@の%2$lld月分 ¥%3$lld が未払いです` |
| 1 件・ongoing | 新 `%1$@の%2$lld月分の支払いがまだです` (en: `%1$@'s allowance for month %2$lld is not paid yet`) |
| 複数・ongoing なし | 今のまま (合計つき) |
| 複数・ongoing あり | 各行は ongoing だけ新 `%1$@%2$lld月分` (en: `%1$@ month %2$lld`)、ほかは今の `(¥)` つき。全体は新 `%1$@ の支払いがまだです` (en: `%1$@ are not paid yet`)。合計は出さない |

- [ ] **Step 1: Write the failing tests** (日付はすべて `Calendar.current` で固定の年月日から作り、`now:` に渡す。子 `さくら`、coinRate 100、通知時刻 9:00)
  - `testOngoingMonthIsListedWithoutAmount`: now = 2026-11-28 10:00。10 月の記録 1 件 (¥100)・11 月の記録 3 件 (¥300)。trigger = 2026-12-01 9:00。本文に `10月` と `¥100` と `11月` を含み、`¥300`・`¥400`・`合計` を含まない
  - `testSingleOngoingMonthUsesNoAmountText`: now = 2026-11-28 10:00、11 月のみ ¥300 → 本文 == `さくらの11月分の支払いがまだです`
  - `testOnFirstDayBeforeReminderTimeSchedulesToday`: now = 2026-12-01 08:00、11 月 ¥300 → trigger = 2026-12-01 9:00、本文に `¥300`
  - `testOnFirstDayAfterReminderTimeSchedulesNextMonth`: now = 2026-12-01 10:00、11 月 ¥300 → trigger = 2027-01-01 9:00、本文に `11月` と `¥300`
  - `testOngoingDecemberSchedulesJanuaryNextYear`: now = 2026-12-28 10:00、12 月 ¥300 → trigger = 2027-01-01、本文 == `さくらの12月分の支払いがまだです`
  - `testRescheduleUsesSettingsChangedByAnotherInstance`: service A を作る → 同じ UserDefaults で service B を作り `isEnabled = true`, `reminderHour = 7` → A の `reschedule()` で add 1 件、trigger の hour == 7
- [ ] **Step 2: Run** テストクラス → 新しいテストが FAIL (コンパイルエラーか、11/28 の 2 件は `addCallCount == 0`)
- [ ] **Step 3: Implement** computed property 化、`now`、`nextReminderDate(after:)`、`collectUnpaidPeriods(referenceDate:)`、本文の規則。xcstrings に 3 キーを `xcstrings-bulk-update` の手順で足す
- [ ] **Step 4: Run** テストクラス全体 → `** TEST SUCCEEDED **`
- [ ] **Step 5: Mutation** 本文で ongoing の判定を外す (常に額つき) → `testOngoingMonthIsListedWithoutAmount` と `testSingleOngoingMonthUsesNoAmountText` が FAIL → 戻して GREEN
- [ ] **Step 6: Commit** `fix(#332): 月初の支払いリマインドに、終わったばかりの月を入れる`

### Task 3: 支払い・記録・子どもの変更で予約し直す

**Files:**
- Modify: `app/OtetsudaiCoin/.../NotificationManager.swift` (`grep -rln "class NotificationManager" app/OtetsudaiCoin`)
- Modify: `app/OtetsudaiCoin/Presentation/ViewModels/MonthlySummaryViewModel.swift:123` 付近 (保存の成功後だけ通知)
- Modify: `app/OtetsudaiCoin/Domain/Services/PaymentReminderNotificationService.swift`
- Modify: `app/OtetsudaiCoin/ContentView.swift` (初期化の `Task` の do/catch の後で監視を始める。seeder の通知 `ContentView.swift:212-213` より後)
- Test: `PaymentReminderNotificationServiceTests.swift`、`MonthlySummaryViewModel` の既存テストファイル (`find app -name "MonthlySummaryViewModel*Tests.swift" -not -path "*build*"`)

**Interfaces:**
- Consumes: Task 2 の service
- Produces:
  - `Notification.Name.allowancePaymentUpdated`、`NotificationManager.notifyAllowancePaymentUpdated()`
  - service に `func startObservingDataChanges(center: NotificationCenter = .default)`: `.helpRecordUpdated` / `.childrenUpdated` / `.allowancePaymentUpdated` を購読 (`receive(on:)` は付けず同期で受ける)。受けたら `pendingReschedule?.cancel()` → `pendingReschedule = Task { try? await reschedule() }`
  - `private(set) var pendingReschedule: Task<Void, Never>?` (テストが `await service.pendingReschedule?.value` で待つ)
  - `reschedule()` は add の直前に `Task.isCancelled` なら add しない

- [ ] **Step 1: Write the failing tests**
  - `testPaymentNotificationReschedulesAndDropsPaidMonth`: 専用の `NotificationCenter()` を渡して監視。10 月 ¥100 未払い (now = 2026-11-28) → `reschedule()` で add 1。支払い 10 月 ¥100 を mock に入れ、`.allowancePaymentUpdated` を post → `await pendingReschedule?.value` → `removeCallCount == 2`、`addCallCount == 1` (払った月で作り直さない)
  - `testHelpRecordNotificationReschedules`: 未払いなしで開始 → 10 月の記録を足して `.helpRecordUpdated` を post → add 1
  - `testSecondChangeCancelsFirstReschedule`: 2 回続けて post → 待つ → `addCallCount == 1`
  - `MonthlySummaryViewModel` の支払い成功で `.allowancePaymentUpdated` が出る (`expectation(forNotification:object:)`)。保存が失敗したときは出ない
- [ ] **Step 2: Run** → FAIL (未定義)
- [ ] **Step 3: Implement** 上の Interfaces どおり。ContentView は do/catch の後に `paymentReminderService.startObservingDataChanges()`
- [ ] **Step 4: Run** unit 全体 (`-only-testing:OtetsudaiCoinTests`) → `** TEST SUCCEEDED **`
- [ ] **Step 5: Commit** `fix(#332): 支払い・記録・子どもの変更で支払いリマインドを予約し直す`

## 範囲の外 (PR に書く)

- お手伝いの単価の変更・削除 (`TaskManagementViewModel.swift:82/92/102`) は通知を出していない (`notifyTasksUpdated` の呼び出しは 0 件)。単価の変更では予約し直さず、次の起動で直る
- 支払いの取り消しの経路は無い (支払いの書き込みは `MonthlySummaryViewModel.swift:123` だけ)
