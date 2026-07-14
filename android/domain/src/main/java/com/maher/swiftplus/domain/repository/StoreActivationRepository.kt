package com.maher.swiftplus.domain.repository

import com.maher.swiftplus.domain.model.DomainResult
import com.maher.swiftplus.domain.model.StoreActivationData

interface StoreActivationRepository {
    suspend fun validateStoreCode(storeCode: String): DomainResult<StoreActivationData>
    suspend fun verifyRuntimeConfig(activationToken: String): DomainResult<String?>
    suspend fun saveActivationState(storeId: String, primaryColor: String?, backgroundColor: String?, logoUrl: String?)
    suspend fun getStoreCode(): String?
}
