//
//  AllNightsView.swift
//  Doze
//

import SwiftUI

/// Every logged night, grouped by month, newest first. Tap a night to edit it;
/// swipe left to delete it.
struct AllNightsView: View {
    let viewModel: LogsViewModel
    let onEdit: (LogsViewModel.Night) -> Void
    let onDelete: (SleepRecord) -> Void

    var body: some View {
        List {
            ForEach(viewModel.history) { month in
                Section {
                    ForEach(month.nights) { night in
                        Button { onEdit(night) } label: {
                            NightRow(dayText: viewModel.dayText(night.day), content: viewModel.rowContent(for: night))
                        }
                        .buttonStyle(.plain)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.dozeSurface)
                        .listRowSeparatorTint(.dozeStroke)
                        .swipeActions(edge: .trailing) {
                            if let record = night.record {
                                Button("Delete", role: .destructive) { onDelete(record) }
                                    .tint(.dozeError)
                            }
                        }
                    }
                } header: {
                    Text(month.title)
                        .font(.headline)
                        .foregroundStyle(.dozeTextPrimary)
                        .textCase(nil)
                }
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
        .background(Color.dozeCanvas.ignoresSafeArea())
        .navigationTitle("All nights")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(Color.dozeCanvas, for: .navigationBar)
    }
}
