import StoreKit
import StoreKitTest
import XCTest

final class ShopTests: XCTestCase {
    func testSessionBuysTheProduct() async throws {
        let session = try SKTestSession(configurationFileNamed: "Shop")
        session.disableDialogs = true
        session.clearTransactions()
        let products = try await Product.products(for: ["dev.xenobox.shop.pro"])
        XCTAssertEqual(products.map(\.id), ["dev.xenobox.shop.pro"])
        try await session.buyProduct(identifier: "dev.xenobox.shop.pro")
        XCTAssertEqual(session.allTransactions().count, 1)
    }
}
