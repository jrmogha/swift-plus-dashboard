package com.maher.swiftplus.core.model

sealed class DomainError(message: String? = null) : Exception(message) {
    object InvalidStoreCode : DomainError()
    object StoreDisabled : DomainError()
    object StoreExpired : DomainError()
    object StoreMaintenance : DomainError()
    object ServiceNotConfigured : DomainError()
    object Forbidden : DomainError()
    object InvalidActivationToken : DomainError()
    object ExpiredActivationToken : DomainError()
    object InvalidCredentials : DomainError()
    object NetworkUnavailable : DomainError()
    object ServiceUnavailable : DomainError()
    object SecureStorageFailure : DomainError()
    object UnknownSafeError : DomainError()
}
