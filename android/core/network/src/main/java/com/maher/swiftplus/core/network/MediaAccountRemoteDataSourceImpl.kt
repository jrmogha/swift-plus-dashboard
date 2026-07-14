package com.maher.swiftplus.core.network

import com.maher.swiftplus.core.network.model.XtreamAuthResponse
import io.ktor.client.HttpClient
import io.ktor.client.call.body
import io.ktor.client.request.get
import io.ktor.client.request.parameter
import io.ktor.client.request.url
import io.ktor.http.URLBuilder
import io.ktor.http.appendPathSegments
import io.ktor.http.takeFrom
import javax.inject.Inject

class MediaAccountRemoteDataSourceImpl @Inject constructor(
    private val httpClient: HttpClient
) : MediaAccountRemoteDataSource {

    override suspend fun authenticate(baseUrl: String, username: String, password: String): XtreamAuthResponse {
        val finalUrl = URLBuilder().apply {
            takeFrom(baseUrl)
            appendPathSegments("player_api.php")
        }.buildString()

        return httpClient.get {
            url(finalUrl)
            parameter("username", username)
            parameter("password", password)
        }.body()
    }
}
