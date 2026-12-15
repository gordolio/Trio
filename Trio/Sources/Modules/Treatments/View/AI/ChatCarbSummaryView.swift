import SwiftUI

/// An embedded carb summary component for the chat view
/// Shows current food items with an expandable tree and "Accept" button
struct ChatCarbSummaryView: View {
    let items: [AIFoodItem]
    let canAccept: Bool
    let isUpdating: Bool
    let onAccept: (() -> Void)?
    var onAcceptPublished: ((UUID) -> Void)?
    var onRejectPublished: ((UUID) -> Void)?

    @State private var isExpanded = false
    @State private var nutrientDisplay: NutrientDisplayMode = .carbs

    private var totalCarbs: Double { items.reduce(0) { $0 + $1.carbs } }
    private var totalFat: Double { items.reduce(0) { $0 + $1.fat } }
    private var totalProtein: Double { items.reduce(0) { $0 + $1.protein } }

    private func cycleNutrient() {
        withAnimation(.easeInOut(duration: 0.15)) {
            nutrientDisplay = nutrientDisplay.next
        }
    }

    private var hasPublishedItems: Bool {
        items.contains { $0.source == .published }
    }

    private var allPublished: Bool {
        items.allSatisfy { $0.source == .published }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header with total
            AICarbSummaryHeader(
                totalCarbs: totalCarbs,
                totalFat: totalFat,
                totalProtein: totalProtein,
                items: items,
                isUpdating: isUpdating,
                hasPublishedItems: hasPublishedItems,
                allPublished: allPublished,
                publishedItems: items.filter { $0.source == .published },
                onAcceptPublished: onAcceptPublished,
                onRejectPublished: onRejectPublished,
                nutrientDisplay: nutrientDisplay,
                onCycleNutrient: cycleNutrient
            )

            // Expandable item list
            if !items.isEmpty {
                expandableItemList
            }

            // Accept button
            if canAccept, onAccept != nil {
                acceptButton
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(16)
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .stroke(Color(.separator).opacity(0.5), lineWidth: 1)
        )
    }

    private var expandableItemList: some View {
        VStack(spacing: 0) {
            // Expand/collapse button
            Button(action: {
                withAnimation(.easeInOut(duration: 0.2)) {
                    isExpanded.toggle()
                }
            }) {
                HStack {
                    Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.secondary)
                        .frame(width: 14)

                    Text(
                        isExpanded
                            ? String(localized: "Hide items", table: "Fork", comment: "Toggle to show/hide food items")
                            : String(localized: "Show items", table: "Fork", comment: "Toggle to show/hide food items")
                    )
                    .font(.caption)
                    .foregroundColor(.secondary)

                    Spacer()
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            // Item list (when expanded)
            if isExpanded {
                VStack(spacing: 0) {
                    ForEach(items) { item in
                        chatItemRow(item: item)

                        if item.id != items.last?.id {
                            Divider()
                                .padding(.leading, 24)
                        }
                    }
                }
                .transition(.opacity.combined(with: .move(edge: .top)))
            }
        }
    }

    private func chatItemRow(item: AIFoodItem) -> some View {
        HStack(spacing: 6) {
            if let emoji = item.emoji, !emoji.isEmpty {
                Text(emoji)
                    .font(.callout)
            }

            Text(item.name)
                .font(.callout)
                .foregroundColor(.primary)
                .lineLimit(1)
                .truncationMode(.tail)

            if item.source == .published {
                PublishedBadge(
                    style: .badge,
                    items: [item],
                    onAccept: onAcceptPublished,
                    onReject: onRejectPublished
                )
            }

            Spacer(minLength: 8)

            AnimatedNutrientValue(
                carbs: item.carbs,
                fat: item.fat,
                protein: item.protein,
                mode: nutrientDisplay,
                valueFont: .callout,
                altValueFont: .caption,
                unitFont: .caption2,
                valueColor: .primary,
                unitColor: .secondary
            )
            .contentShape(Rectangle())
            .onTapGesture {
                cycleNutrient()
            }
        }
        .padding(.vertical, 6)
        .padding(.leading, 4)
    }

    private var acceptButton: some View {
        Button(action: {
            onAccept?()
        }) {
            HStack {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 16))
                Text("Accept These Values", tableName: "Fork", comment: "Button to accept AI carb estimates")
                    .font(.subheadline.bold())
            }
            .foregroundColor(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Color.accentColor)
            .cornerRadius(10)
        }
        .disabled(isUpdating)
        .opacity(isUpdating ? 0.6 : 1.0)
    }
}

/// A compact inline version of the carb summary for sticky header
struct CompactCarbSummaryView: View {
    let items: [AIFoodItem]
    let isUpdating: Bool
    let onExpand: () -> Void
    let onAccept: () -> Void

    @State private var nutrientDisplay: NutrientDisplayMode = .carbs

    private var totalCarbs: Double { items.reduce(0) { $0 + $1.carbs } }
    private var totalFat: Double { items.reduce(0) { $0 + $1.fat } }
    private var totalProtein: Double { items.reduce(0) { $0 + $1.protein } }

    private func cycleNutrient() {
        withAnimation(.easeInOut(duration: 0.15)) {
            nutrientDisplay = nutrientDisplay.next
        }
    }

    private var compactItemLabel: String {
        if items.count == 1, let item = items.first, item.servingUnit != "Serving" {
            let count = Int(item.servingCount)
            return "\(count) \(item.servingUnit)"
        }
        return String(localized: "\(items.count) items", table: "Fork", comment: "Item count in compact view")
    }

    var body: some View {
        HStack(spacing: 12) {
            // AI indicator and total
            HStack(spacing: 6) {
                AnimatedSparkleIcon(isAnimating: isUpdating)

                AnimatedNutrientValue(
                    carbs: totalCarbs,
                    fat: totalFat,
                    protein: totalProtein,
                    mode: nutrientDisplay,
                    valueFont: .headline,
                    altValueFont: .subheadline,
                    unitFont: .caption,
                    valueColor: .primary,
                    unitColor: .secondary
                )

                Text("(\(compactItemLabel))", tableName: "Fork")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .totalShimmer(isAnimating: isUpdating)
            .contentShape(Rectangle())
            .onTapGesture {
                cycleNutrient()
            }

            Spacer()

            // Expand button
            Button(action: onExpand) {
                Image(systemName: "chevron.down.circle")
                    .font(.system(size: 20))
                    .foregroundColor(.secondary)
            }
            .buttonStyle(.plain)

            // Quick accept button
            Button(action: onAccept) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 24))
                    .foregroundColor(.accentColor)
            }
            .buttonStyle(.plain)
            .disabled(isUpdating)
            .opacity(isUpdating ? 0.6 : 1.0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(Color(.systemBackground))
        .shadow(color: Color.black.opacity(0.1), radius: 4, y: 2)
    }
}

#if DEBUG
    struct ChatCarbSummaryView_Previews: PreviewProvider {
        static var previews: some View {
            let sampleItems = [
                AIFoodItem(name: "Sandwich (turkey, cheese)", carbs: 32, emoji: "🥪", fat: 14, protein: 22),
                AIFoodItem(name: "Apple", carbs: 15, emoji: "🍎", fat: 0, protein: 0),
                AIFoodItem(name: "Diet Soda", carbs: 0, emoji: "🥤", fat: 0, protein: 0)
            ]

            ScrollView {
                VStack(spacing: 20) {
                    ChatCarbSummaryView(
                        items: sampleItems,
                        canAccept: true,
                        isUpdating: false,
                        onAccept: { print("Accept") }
                    )

                    ChatCarbSummaryView(
                        items: sampleItems,
                        canAccept: true,
                        isUpdating: true,
                        onAccept: { print("Accept") }
                    )

                    CompactCarbSummaryView(
                        items: sampleItems,
                        isUpdating: false,
                        onExpand: { print("Expand") },
                        onAccept: { print("Accept") }
                    )
                }
                .padding()
            }
        }
    }
#endif
