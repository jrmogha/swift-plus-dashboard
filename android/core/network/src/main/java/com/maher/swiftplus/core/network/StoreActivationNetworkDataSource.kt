package com.maher.swiftplus.core.network

import com.maher.swiftplus.core.network.model.GetRuntimeConfigRequest
import com.maher.swiftplus.core.network.model.GetRuntimeConfigResponse
import com.maher.swiftplus.core.network.model.ValidateStoreCodeRequest
import com.maher.swiftplus.core.network.model.ValidateStoreCodeResponse

interface StoreActivationNetworkDataSource {
    suspend fun validateStoreCode(request: ValidateStoreCodeRequest): ValidateStoreCodeResponse
    suspend fun getStoreRuntimeConfig(request: GetRuntimeConfigRequest): GetRuntimeConfigResponse
}
