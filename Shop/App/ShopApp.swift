import StoreKit
import SwiftUI

@main
struct ShopApp: App {
    var body: some Scene {
        WindowGroup { ShopView() }
    }
}

struct ShopView: View {
    @State private var product: Product?
    @State private var status = "loading"

    var body: some View {
        VStack(spacing: 20) {
            Text(status).accessibilityIdentifier("status")
            Button("Buy", action: buy).disabled(product == nil)
        }
        .task {
            do {
                product = try await Product.products(for: ["dev.xenobox.shop.pro"]).first
                status = product.map { "\($0.displayName) \($0.price)" } ?? "no products"
            } catch {
                status = "error \(error)"
            }
        }
    }

    private func buy() {
        guard let product else { return }
        Task {
            do {
                switch try await product.purchase() {
                case .success(.verified): status = "bought"
                case .success(.unverified): status = "unverified"
                case .userCancelled: status = "cancelled"
                case .pending: status = "pending"
                @unknown default: status = "unknown"
                }
            } catch {
                status = "error \(error)"
            }
        }
    }
}
