import SwiftUI

struct HelpRecordEditView: View {
    @Bindable var viewModel: HelpRecordEditViewModel
    @Environment(\.dismiss) private var dismiss
    @State private var showingDeleteAlert = false
    
    var body: some View {
        NavigationStack {
            Form {
                taskSelectionSection
                dateTimeSection
                actionSection
            }
            .navigationTitle("記録を編集")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar(content: {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("キャンセル") {
                        dismiss()
                    }
                }
                
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("保存") {
                        viewModel.saveChanges()
                    }
                    .disabled(!viewModel.hasChanges || viewModel.isLoading)
                    .fontWeight(.semibold)
                }
            })
        }
        .onChange(of: viewModel.successMessage) { _, successMessage in
            if successMessage != nil {
                DebugLogger.info("Success message received, dismissing view: \(successMessage ?? "unknown")")
                dismiss()
            }
        }
        .onAppear {
            DebugLogger.info("HelpRecordEditView appeared")
            viewModel.loadData()
        }
        .onDisappear {
            DebugLogger.info("HelpRecordEditView disappeared")
        }
        .alert("削除確認", isPresented: $showingDeleteAlert) {
            Button("削除", role: .destructive) {
                viewModel.deleteRecord()
            }
            Button("キャンセル", role: .cancel) { }
        } message: {
            Text("この記録を削除しますか？この操作は取り消せません。")
        }
        .commonAlerts(
            errorMessage: viewModel.errorMessage,
            successMessage: viewModel.successMessage,
            onErrorDismiss: { viewModel.clearMessages() },
            onSuccessDismiss: { 
                viewModel.clearMessages()
                dismiss()
            }
        )
    }
    
    private var taskSelectionSection: some View {
        Section(header: Text("お手伝い内容")) {
            if viewModel.isLoading {
                HStack {
                    ProgressView()
                        .scaleEffect(0.8)
                        .onAppear {
                            DebugLogger.debug("ProgressView appeared - showing loading state")
                        }
                    Text("読み込み中...")
                        .foregroundColor(.secondary)
                }
                .padding(.vertical, 8)
            } else if viewModel.availableTasks.isEmpty {
                VStack {
                    Image(systemName: "exclamationmark.triangle")
                        .foregroundColor(.orange)
                        .font(.title2)
                    Text("利用可能なタスクがありません")
                        .foregroundColor(.secondary)
                        .font(.caption)
                        .onAppear {
                            DebugLogger.warning("No available tasks message displayed to user")
                        }
                    Button("再読み込み") {
                        DebugLogger.info("Manual refresh button tapped by user")
                        viewModel.loadData()
                    }
                    .buttonStyle(.bordered)
                    .font(.caption)
                }
                .padding(.vertical, 8)
            } else {
                ForEach(viewModel.availableTasks, id: \.id) { task in
                    TaskSelectionRow(
                        task: task,
                        isSelected: viewModel.selectedTask?.id == task.id,
                        onSelect: {
                            viewModel.selectedTask = task
                        }
                    )
                }
            }
        }
    }
    
    private var dateTimeSection: some View {
        // #346: 記録画面と同じく日付だけを選び、未来の日は選べない (時刻は保存時に 12:00 にそろう)
        Section(header: Text("記録日")) {
            DatePicker(
                "日付",
                selection: $viewModel.recordedDate,
                in: ...viewModel.latestSelectableDate,
                displayedComponents: .date
            )
            .datePickerStyle(CompactDatePickerStyle())
        }
    }
    
    private var actionSection: some View {
        Section {
            // 保存ボタン
            Button(action: {
                viewModel.saveChanges()
            }) {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                    Text("変更を保存")
                }
            }
            .primaryButton()
            .disabled(!viewModel.hasChanges || viewModel.isLoading)
            
            // 削除ボタン
            Button(action: {
                showingDeleteAlert = true
            }) {
                HStack {
                    Image(systemName: "trash")
                    Text("記録を削除")
                }
            }
            .destructiveButton()
            .disabled(viewModel.isLoading)
        }
    }
}

struct TaskSelectionRow: View {
    let task: HelpTask
    let isSelected: Bool
    let onSelect: () -> Void
    
    var body: some View {
        Button(action: onSelect) {
            HStack {
                // タスクアイコン (32pt / .title3 は行レイアウト用の縮小版)。
                // ZStack + 非拘束 Text / VoiceOver hidden / 円塗りトークンは TaskIconView に集約 (#200)
                TaskIconView(task: task, isSelected: isSelected, size: 32, font: .title3)
                
                // タスク情報
                VStack(alignment: .leading, spacing: 4) {
                    Text(task.displayName)
                        .font(.headline)
                        .foregroundColor(.primary)
                        .lineLimit(1)
                    
                    // #353: 無効のお手伝い (記録のお手伝いだけ一覧に出る) には「無効」と添える
                    Text(task.isActive ? "お手伝いタスク" : "無効")
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
                
                Spacer()
                
                // 選択インジケータ
                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(AccessibilityColors.brandPrimary)
                }
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(PlainButtonStyle())
        // 円塗りの選択差分が控えめになったため、VoiceOver には trait で選択状態を明示する
        // (TaskCardView / TutorialTaskCardView と同じパターン)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    @Previewable @State var previewViewModel: HelpRecordEditViewModel?
    
    Group {
        if let viewModel = previewViewModel {
            HelpRecordEditView(viewModel: viewModel)
        } else {
            Text("Loading...")
        }
    }
    .task {
        await MainActor.run {
            let context = PersistenceController.preview.container.viewContext
            let helpRecordRepository = CoreDataHelpRecordRepository(context: context)
            let helpTaskRepository = CoreDataHelpTaskRepository(context: context)
            
            let child = Child(id: UUID(), name: "太郎", themeColor: "#E8590C")
            let record = HelpRecord(id: UUID(), childId: child.id, helpTaskId: UUID(), recordedAt: Date())
            
            previewViewModel = HelpRecordEditViewModel(
                helpRecord: record,
                child: child,
                helpRecordRepository: helpRecordRepository,
                helpTaskRepository: helpTaskRepository
            )
        }
    }
}