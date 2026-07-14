package com.maher.swiftplus.domain.usecase

import com.maher.swiftplus.domain.model.DomainError
import com.maher.swiftplus.domain.model.DomainResult
import com.maher.swiftplus.domain.repository.StoreActivationRepository
import com.maher.swiftplus.domain.repository.ServiceHostRepository
import com.maher.swiftplus.domain.model.ServiceHost
import javax.inject.Inject

class ActivateStoreUseCase @Inject constructor(
    private val repository: StoreActivationRepository,
    private val serviceHostRepository: ServiceHostRepository
) {
    suspend operator fun invoke(storeCode: String): DomainResult<Unit> {
        val validateResult = repository.validateStoreCode(storeCode)
        if (validateResult is DomainResult.Error) {
            return validateResult
        }

        val activationData = (validateResult as DomainResult.Success).data
        val configResult = repository.verifyRuntimeConfig(activationData.activationToken)

        if (configResult is DomainResult.Error) {
            return configResult
        }

        val configUrl = (configResult as DomainResult.Success).data
        if (configUrl.isNullOrBlank()) {
            return DomainResult.Error(DomainError.ServiceNotConfigured)
        }

        serviceHostRepository.setServiceHost(ServiceHost(configUrl, activationData.store))

        // We DO NOT persist safe store metadata here anymore.
        // It will be persisted securely only after a successful media account authentication.

        return DomainResult.Success(Unit)
    }
}
