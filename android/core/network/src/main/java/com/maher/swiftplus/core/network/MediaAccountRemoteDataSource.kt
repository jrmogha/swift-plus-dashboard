package com.maher.swiftplus.core.network

import com.maher.swiftplus.core.network.model.XtreamAuthResponse

interface MediaAccountRemoteDataSource {
    suspend fun authenticate(baseUrl: String, username: String, password: String): XtreamAuthResponse
}
