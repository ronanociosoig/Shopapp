import SwiftUI
import CheckoutAPI

struct PaymentEntryView: View {
    let model: CheckoutModel
    let address: ShippingAddress
    @Environment(\.checkoutCurrencyFormatter) private var currencyFormatter

    @State private var cardNumber   = ""
    @State private var expiry       = ""
    @State private var cvv          = ""
    @State private var isSubmitting: Bool

    /// `isSubmitting` seeds the in-flight state, so a test can render it.
    init(model: CheckoutModel, address: ShippingAddress, isSubmitting: Bool = false) {
        self.model = model
        self.address = address
        _isSubmitting = State(initialValue: isSubmitting)
    }

    var body: some View {
        Form {
            Section(Strings.shippingToHeader) {
                Text(address.formatted)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section(Strings.cardSectionHeader) {
                TextField(Strings.cardNumberPlaceholder, text: $cardNumber)
                    .keyboardType(.numberPad)
                    .textContentType(.creditCardNumber)
                HStack {
                    TextField(Strings.expiryPlaceholder, text: $expiry)
                        .keyboardType(.numbersAndPunctuation)
                    TextField(Strings.cvvPlaceholder, text: $cvv)
                        .keyboardType(.numberPad)
                }
            }

            Section {
                HStack {
                    Text(Strings.orderTotal)
                    Spacer()
                    CheckoutPriceText(model.subtotal, formatter: currencyFormatter)
                }
            }
        }
        .navigationTitle(Strings.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                if isSubmitting {
                    ProgressView()
                } else {
                    Button(Strings.payNow) { submitPayment() }
                        .disabled(!isValid)
                }
            }
        }
    }

    private var isValid: Bool {
        cardNumber.count >= 15 && expiry.count == 5 && cvv.count >= 3
    }

    private func submitPayment() {
        isSubmitting = true
        let token = "tok_\(cardNumber.suffix(4))"
        Task { @MainActor in
            await model.submitPayment(address: address, cardToken: token)
            isSubmitting = false
        }
    }
}

// MARK: - Strings

private enum Strings {
    static let navigationTitle       = "Payment"
    static let shippingToHeader      = "Shipping to"
    static let cardSectionHeader     = "Credit / Debit Card"
    static let cardNumberPlaceholder = "Card number"
    static let expiryPlaceholder     = "MM/YY"
    static let cvvPlaceholder        = "CVV"
    static let orderTotal            = "Order total"
    static let payNow                = "Pay now"
}
