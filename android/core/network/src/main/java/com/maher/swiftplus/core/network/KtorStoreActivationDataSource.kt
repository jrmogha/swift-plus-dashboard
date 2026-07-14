package com.maher.swiftplus.core.network

import com.maher.swiftplus.core.network.model.GetRuntimeConfigRequest
import com.maher.swiftplus.core.network.model.GetRuntimeConfigResponse
import com.maher.swiftplus.core.network.model.ValidateStoreCodeRequest
import com.maher.swiftplus.core.network.model.ValidateStoreCodeResponse
import io.ktor.client.HttpClient
import io.ktor.client.call.body
import io.ktor.client.request.header
import io.ktor.client.request.post
import io.ktor.client.request.setBody
import io.ktor.http.ContentType
import io.ktor.http.contentType
import javax.inject.Inject

class KtorStoreActivationDataSource @Inject constructor() : StoreActivationNetworkDataSource {
    
    private val client: HttpClient = NetworkClient.client
    private val baseUrl = BuildConfig.ANDROID_SUPABASE_URL
    private val anonKey = BuildConfig.ANDROID_SUPABASE_ANON_KEY

    override suspend fun validateStoreCode(request: ValidateStoreCodeRequest): ValidateStoreCodeResponse {
        val url = "$baseUrl/functions/v1/validate_store_code"
        return client.post(url) {
            header("Authorization", "Bearer $anonKey")
            header("apikey", anonKey)
            contentType(ContentType.Application.Json)
            setBody(request)
        }.body()
    }

    override suspend fun getStoreRuntimeConfig(request: GetRuntimeConfigRequest): GetRuntimeConfigResponse {
        val url = "$baseUrl/functions/v1/get_store_runtime_config"
        return client.post(url) {
            header("Authorization", "Bearer $anonKey")
            header("apikey", anonKey)
            contentType(ContentType.Application.Json)
            setBody(request)
        }.body()
    }
}
