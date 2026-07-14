package com.maher.swiftplus.core.model

enum class AppState {
    Loading,
    LanguageSelection,
    StoreActivation,
    StoreValidationLoading,
    StoreActivationError,
    AccountSetup,
    AccountAuthenticationLoading,
    AccountAuthenticationError,
    Authenticated,
    MainApplication,
    Maintenance,
    StoreDisabled,
    StoreExpired
}
