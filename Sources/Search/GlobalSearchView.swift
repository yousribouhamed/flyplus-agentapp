import SwiftUI

/// Full-screen global search opened from the home search field.
/// Searches jobs, luggage, job IDs, and services with live results.
struct GlobalSearchView: View {
    var showsCancel = true
    var onSelect: (SearchResult) -> Void = { _ in }

    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @FocusState private var isFocused: Bool

    private var results: [SearchResult] {
        GlobalSearch.results(for: query)
    }

    private var grouped: [(category: SearchCategory, items: [SearchResult])] {
        SearchCategory.allCases.compactMap { category in
            let items = results.filter { $0.category == category }
            return items.isEmpty ? nil : (category, items)
        }
    }

    private var isSearching: Bool {
        !query.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        ZStack {
            Theme.canvas.ignoresSafeArea()

            VStack(spacing: 0) {
                searchBar

                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        if !isSearching {
                            suggestions
                        } else if results.isEmpty {
                            emptyState
                        } else {
                            resultsList
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 18)
                    .padding(.bottom, 40)
                }
                .scrollDismissesKeyboard(.interactively)
                .scrollIndicators(.hidden)
            }
        }
        .onAppear { isFocused = true }
    }

    // MARK: Search bar

    private var searchBar: some View {
        HStack(spacing: 12) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Theme.muted)

                TextField("", text: $query, prompt: Text("Search jobs, luggage, services").foregroundColor(Theme.muted))
                    .font(Theme.font(.subheadline, weight: .semibold))
                    .foregroundStyle(.primary)
                    .tint(Theme.brand)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .focused($isFocused)

                if isSearching {
                    Button {
                        query = ""
                        isFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.muted)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
            .frame(height: 50)
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 16))

            if showsCancel {
                Button("Cancel") { dismiss() }
                    .font(Theme.font(.subheadline, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .padding(.bottom, 6)
    }

    // MARK: Results

    private var resultsList: some View {
        ForEach(grouped, id: \.category) { group in
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 7) {
                    Image(systemName: group.category.icon)
                        .font(.system(size: 12, weight: .bold))
                    Text(group.category.rawValue)
                        .font(Theme.font(.subheadline, weight: .black))
                    Text("\(group.items.count)")
                        .font(Theme.font(.caption2, weight: .black))
                        .foregroundStyle(.white)
                        .frame(minWidth: 20, minHeight: 20)
                        .background(Theme.brand, in: Circle())
                    Spacer()
                }
                .foregroundStyle(Theme.muted)

                VStack(spacing: 10) {
                    ForEach(group.items) { result in
                        SearchResultRow(result: result) {
                            onSelect(result)
                        }
                    }
                }
            }
        }
    }

    // MARK: Suggestions (empty query)

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Suggested")
                .font(Theme.font(.subheadline, weight: .black))
                .foregroundStyle(Theme.muted)

            VStack(spacing: 10) {
                ForEach(GlobalSearch.suggestions()) { result in
                    SearchResultRow(result: result) {
                        onSelect(result)
                    }
                }
            }

            Text("Try searching")
                .font(Theme.font(.subheadline, weight: .black))
                .foregroundStyle(Theme.muted)
                .padding(.top, 6)

            FlowChips(chips: ["Check-in", "Door to Airport", "14184915", "BA2490", "Driver"]) { chip in
                query = chip
            }
        }
    }

    // MARK: Empty state

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 40, weight: .bold))
                .foregroundStyle(Theme.muted.opacity(0.6))
                .frame(width: 90, height: 90)
                .glassEffect(.regular, in: .circle)

            Text("No results for \"\(query)\"")
                .font(Theme.font(.headline, weight: .black))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)

            Text("Try a job name, luggage code, job ID, flight, or a service.")
                .font(Theme.font(.subheadline, weight: .semibold))
                .foregroundStyle(Theme.muted)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }
}

// MARK: - Result row

private struct SearchResultRow: View {
    let result: SearchResult
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: result.icon)
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(result.tint)
                    .frame(width: 46, height: 46)
                    .background(result.tint.opacity(0.14), in: RoundedRectangle(cornerRadius: 14, style: .continuous))

                VStack(alignment: .leading, spacing: 3) {
                    Text(result.title)
                        .font(Theme.font(.headline, weight: .black))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Text(result.subtitle)
                        .font(Theme.font(.caption, weight: .semibold))
                        .foregroundStyle(Theme.muted)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                if let badge = result.badge {
                    Text(badge)
                        .font(Theme.font(.caption2, weight: .black))
                        .foregroundStyle(result.tint)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(result.tint.opacity(0.14), in: Capsule())
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Theme.muted)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.72), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(.white.opacity(0.7), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Suggestion chips

private struct FlowChips: View {
    let chips: [String]
    let onTap: (String) -> Void

    private let columns = [GridItem(.adaptive(minimum: 90), spacing: 10)]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
            ForEach(chips, id: \.self) { chip in
                Button {
                    onTap(chip)
                } label: {
                    Text(chip)
                        .font(Theme.font(.caption, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .padding(.horizontal, 14)
                        .frame(height: 38)
                        .frame(maxWidth: .infinity)
                        .background(.white.opacity(0.7), in: Capsule())
                        .overlay(Capsule().stroke(Theme.brand.opacity(0.22), lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }
}

#Preview {
    GlobalSearchView()
}
