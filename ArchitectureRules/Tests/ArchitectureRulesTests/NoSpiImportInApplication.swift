// ADR-0014: the application target reaches a feature through its factory only. An @_spi import
// in Shop means something went past the front door.

import Harmonize
import Testing

@Suite("No @_spi imports in the application")
struct NoSpiImportInApplication {
    @Test
    func applicationImportsHaveNoSpiAttribute() {
        Harmonize.productionCode()
            .on("Shop")
            .sources()
            .imports()
            .withAttribute(named: "_spi")
            .assertEmpty(rule: Self.importRule)
    }

    private static let importRule = Rule(
        title: "Application code must not import a feature with @_spi.",
        category: "module-boundaries",
        rationale: "@_spi(Internals) and @_spi(Scenarios) exist for test-support targets and micro-app scenario builders. The composition root only needs the feature's factory, which is public. An @_spi import in the application means it reached past that front door (ADR-0014).",
        howToFix: "Remove the `@_spi` attribute and use the feature's public factory, such as `DefaultCheckoutFactory`. If the application really needs something only @_spi exposes, add it to the factory's public API first, with a reason.",
        badExample: """
        @_spi(Internals) import Checkout
        """,
        goodExample: """
        import Checkout
        """
    )
}
