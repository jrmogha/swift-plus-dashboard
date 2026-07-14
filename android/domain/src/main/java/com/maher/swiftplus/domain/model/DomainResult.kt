package com.maher.swiftplus.domain.model

sealed interface DomainResult<out T> {
    data class Success<T>(val data: T) : DomainResult<T>
    data class Error(val error: DomainError) : DomainResult<Nothing>
}

sealed interface DomainError {
    object NetworkError : DomainError
    object Unauthorized : DomainError
    object InvalidCode : DomainError
    object StoreDeactivated : DomainError
    object InvalidActivationToken : DomainError
    object ExpiredActivationToken : DomainError
    object InvalidActivationTokenPurpose : DomainError
    object StoreIdMismatch : DomainError
    object Maintenance : DomainError
    object ServiceNotConfigured : DomainError
    object Disabled : DomainError
    object Expired : DomainError
    object NotFound : DomainError
    object InternalSafeError : DomainError
    object InvalidAccountLabel : DomainError
    object InvalidUsername : DomainError
    object InvalidPassword : DomainError
    object InvalidCredentials : DomainError
    object AccountInactive : DomainError
    object AccountExpired : DomainError
    object AccountDisabled : DomainError
    object MalformedServiceResponse : DomainError
    object MissingActivatedStore : DomainError
    object SecureStorageFailure : DomainError
    data class Unknown(val message: String?) : DomainError
}
