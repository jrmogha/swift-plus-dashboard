package com.maher.swiftplus.core.network

import com.google.common.truth.Truth.assertThat
import io.ktor.client.HttpClient
import io.ktor.client.engine.mock.MockEngine
import io.ktor.client.engine.mock.respond
import io.ktor.client.plugins.contentnegotiation.ContentNegotiation
import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.http.headersOf
import io.ktor.serialization.kotlinx.json.json
import kotlinx.coroutines.test.runTest
import kotlinx.serialization.json.Json
import org.junit.Test

class MediaAccountRemoteDataSourceTest {

    @Test
    fun authenticate_success_returnsAuthResponse() = runTest {
        val mockEngine = MockEngine { request ->
            assertThat(request.url.toString()).isEqualTo("https://example.com/player_api.php?username=testuser&password=testpassword")
            respond(
                content = """{"user_info": {"auth": 1, "status": "Active"}}""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, "application/json")
            )
        }

        val httpClient = HttpClient(mockEngine) {
            install(ContentNegotiation) {
                json(Json { ignoreUnknownKeys = true })
            }
        }

        val dataSource = MediaAccountRemoteDataSourceImpl(httpClient)
        val response = dataSource.authenticate("https://example.com", "testuser", "testpassword")

        assertThat(response.userInfo.auth).isEqualTo(1)
        assertThat(response.userInfo.status).isEqualTo("Active")
    }

    @Test
    fun authenticate_failure_returnsAuthZero() = runTest {
        val mockEngine = MockEngine { request ->
            respond(
                content = """{"user_info": {"auth": 0}}""",
                status = HttpStatusCode.OK,
                headers = headersOf(HttpHeaders.ContentType, "application/json")
            )
        }

        val httpClient = HttpClient(mockEngine) {
            install(ContentNegotiation) {
                json(Json { ignoreUnknownKeys = true })
            }
        }

        val dataSource = MediaAccountRemoteDataSourceImpl(httpClient)
        val response = dataSource.authenticate("https://example.com", "testuser", "badpass")

        assertThat(response.userInfo.auth).isEqualTo(0)
    }
}
