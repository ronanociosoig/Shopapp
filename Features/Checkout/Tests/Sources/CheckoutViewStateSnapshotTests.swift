#if canImport(UIKit)
import Testing
import SnapshotTesting
import SwiftUI
@_spi(Internals) @testable import Checkout
import CheckoutTesting

/// View states that setting a destination or funnel step alone does not reach.
@Suite("Checkout — View State Snapshot Tests")
@MainActor
struct CheckoutViewStateSnapshotTests {

    @Test("Address screen explains that there are no saved addresses")
    func addressWithoutSavedAddresses() {
        let model = CheckoutModel(cart: CartItem.stubs)
        assertScreen(AddressFormView(model: model), named: "address_none_saved")
    }

    @Test("Address search with no match shows the no-results state and a clear button")
    func addressSearchWithoutMatch() {
        let model = CheckoutModel(cart: CartItem.stubs)
        model.savedAddresses = ShippingAddress.stubs
        assertScreen(AddressFormView(model: model, searchText: "Madrid"), named: "address_no_match")
    }

    @Test("Delivery & Extras marks opted-in guarantees and adds them to the summary")
    func orderOptionsWithGuarantee() {
        let model = CheckoutModel(cart: CartItem.stubs)
        model.extendedGuaranteeItems = Set(CartItem.stubs.map(\.product.id))
        // Taller than a device, so the lazy Form builds the summary at the bottom.
        assertScreen(OrderOptionsView(model: model, address: .stub), height: 1200, named: "order_options_guarantee")
    }

    @Test("Payment screen shows progress in place of Pay now while submitting")
    func paymentEntrySubmitting() {
        let model = CheckoutModel(cart: CartItem.stubs)
        assertScreen(PaymentEntryView(model: model, address: .stub, isSubmitting: true), named: "payment_submitting")
    }

    @Test("Price text is blank when the formatter cannot format the amount")
    func priceTextWithoutFormattedValue() {
        let view = HStack {
            Text("Total:")
            CheckoutPriceText(9.99, formatter: UnformattableFormatter())
        }
        assertSnapshot(of: view, as: .image(layout: .fixed(width: 200, height: 44)), named: "price_unformattable")
    }

    private func assertScreen(
        _ view: some View,
        height: CGFloat = 844,
        named name: String,
        testName: String = #function
    ) {
        assertSnapshot(
            of: NavigationStack { view },
            as: .image(layout: .fixed(width: 390, height: height)),
            named: name,
            testName: testName
        )
    }
}

private final class UnformattableFormatter: NumberFormatter, @unchecked Sendable {
    override func string(from number: NSNumber) -> String? { nil }
}
#endif
