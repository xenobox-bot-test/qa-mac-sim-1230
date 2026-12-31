import StoreKit
import StoreKitTest
import XCTest

final class ShopTests: XCTestCase {
    func testSessionBuysTheProduct() async throws {
        let file = ProcessInfo.processInfo.environment["STOREKIT_FILE"] ?? "Shop"
        let session = try SKTestSession(configurationFileNamed: file)
        session.resetToDefaultState()
        session.disableDialogs = true
        session.clearTransactions()
        var products: [Product] = []
        for attempt in 1...20 where products.isEmpty {
            products = try await Product.products(for: ["dev.xenobox.shop.pro"])
            print("SHOP file=\(file) attempt=\(attempt) products=\(products.map(\.id))")
            if products.isEmpty { try await Task.sleep(for: .seconds(1)) }
        }
        do {
            let transaction = try await session.buyProduct(identifier: "dev.xenobox.shop.pro")
            print("SHOP bought environment=\(transaction.environment)")
        } catch {
            print("SHOP buy error=\(error)")
        }
        print("SHOP transactions=\(session.allTransactions().count)")
        XCTAssertEqual(products.map(\.id), ["dev.xenobox.shop.pro"])
        XCTAssertEqual(session.allTransactions().count, 1)
    }
}
