package com.maher.swiftplus.domain.usecase

import com.maher.swiftplus.domain.CredentialStore
import com.maher.swiftplus.domain.model.DomainError
import com.maher.swiftplus.domain.model.DomainResult
import com.maher.swiftplus.core.model.MediaCredentials
import com.maher.swiftplus.domain.repository.MediaAccountRepository
import com.maher.swiftplus.domain.repository.ServiceHostRepository
import com.maher.swiftplus.domain.repository.StoreActivationRepository
import javax.inject.Inject

class AuthenticateMediaAccountUseCase @Inject constructor(
    private val serviceHostRepository: ServiceHostRepository,
    private val storeActivationRepository: StoreActivationRepository,
    private val mediaAccountRepository: MediaAccountRepository,
    private val credentialStore: CredentialStore
) {

    suspend operator fun invoke(label: String, user: String, pass: String): DomainResult<Unit> {
        val trimmedLabel = label.trim()
        val trimmedUser = user.trim()
        val trimmedPass = pass.trim()

        if (trimmedLabel.isEmpty()) return DomainResult.Error(DomainError.InvalidAccountLabel)
        if (trimmedUser.isEmpty()) return DomainResult.Error(DomainError.InvalidUsername)
        if (trimmedPass.isEmpty()) return DomainResult.Error(DomainError.InvalidPassword)

        var serviceHost = serviceHostRepository.currentHost.value

        if (serviceHost == null) {
            val storeCode = storeActivationRepository.getStoreCode()
                ?: return DomainResult.Error(DomainError.MissingActivatedStore)

            val validationResult = storeActivationRepository.validateStoreCode(storeCode)
            if (validationResult is DomainResult.Success) {
                val recoveredActivationData = validationResult.data
                val token = recoveredActivationData.activationToken
                val hostResult = storeActivationRepository.verifyRuntimeConfig(token)
                if (hostResult is DomainResult.Success) {
                    val url = hostResult.data
                    if (url != null) {
                        val newServiceHost = com.maher.swiftplus.domain.model.ServiceHost(url, recoveredActivationData.store)
                        serviceHostRepository.setServiceHost(newServiceHost)
                        serviceHost = newServiceHost
                    } else {
                        return DomainResult.Error(DomainError.ServiceNotConfigured)
                    }
                } else if (hostResult is DomainResult.Error) {
                    return DomainResult.Error(hostResult.error)
                }
            } else if (validationResult is DomainResult.Error) {
                return DomainResult.Error(validationResult.error)
            }
        }

        if (serviceHost == null) {
            return DomainResult.Error(DomainError.MissingActivatedStore)
        }

        val authResult = mediaAccountRepository.authenticate(serviceHost.url, trimmedUser, trimmedPass)
        
        return if (authResult is DomainResult.Success) {
            try {
                credentialStore.save(MediaCredentials(trimmedUser, trimmedPass))
                
                serviceHost.storeMetadata?.let { metadata ->
                    storeActivationRepository.saveActivationState(
                        storeId = metadata.id,
                        primaryColor = metadata.primaryColorHex,
                        backgroundColor = metadata.backgroundColorHex,
                        logoUrl = metadata.logoUrl
                    )
                }
                DomainResult.Success(Unit)
            } catch (e: Exception) {
                DomainResult.Error(DomainError.SecureStorageFailure)
            }
        } else {
            authResult
        }
    }
}
