import Testing
import Foundation
@testable import Checkout
import CheckoutTesting

/// Model and test-support decisions that no other suite takes.
@Suite("Checkout — Decision Tests")
@MainActor
struct CheckoutDecisionTests {

    @Test("updateQuantity leaves the cart unchanged for an item that is not in it")
    func updateQuantityIgnoresUnknownItem() {
        let model = CheckoutModel(cart: CartItem.stubs)
        let stranger = CartItem(product: CheckoutProduct.stubs[5])
        model.updateQuantity(for: stranger, quantity: 3)
        #expect(model.cart == CartItem.stubs)
    }

    @Test("Each payment method has its own icon", arguments: [
        (PaymentMethod.creditCard, "creditcard"),
        (.applePay, "apple.logo"),
        (.sofort, "building.columns"),
        (.bizum, "iphone"),
    ])
    func paymentMethodIcon(method: PaymentMethod, icon: String) {
        #expect(method.icon == icon)
    }

    @Test("Continue pushes Delivery & Extras for the selected address")
    func submitSelectedAddressPushesOrderOptions() {
        let model = CheckoutModel()
        model.savedAddresses = [.stub]
        model.selectAddress(.stub)
        model.submitSelectedAddress()
        #expect(model.path == [.orderOptions(.stub)])
    }

    @Test("Continue does nothing while no address is selected")
    func submitSelectedAddressWithoutSelectionDoesNothing() {
        let model = CheckoutModel()
        model.savedAddresses = [.stub]
        model.submitSelectedAddress()
        #expect(model.path.isEmpty)
    }

    @Test("The stub repository estimates delivery by the chosen option", arguments: [
        (DeliveryOption.standard, 5.0),
        (.express, 1.0),
        (.collect, 0.1),
    ])
    func stubDeliveryEstimate(option: DeliveryOption, days: Double) async throws {
        let order = try await StubCheckoutRepository(delay: .zero).placeOrder(
            items: CartItem.stubs,
            address: .stub,
            cardToken: "tok_test",
            deliveryOption: option,
            guaranteeCost: 0
        )
        let estimated = order.estimatedDelivery.timeIntervalSinceNow / (24 * 3600)
        #expect(abs(estimated - days) < 0.01)
    }
}
