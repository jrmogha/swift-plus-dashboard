package com.maher.swiftplus.data.repository

import com.maher.swiftplus.core.network.model.XtreamAuthResponse
import com.maher.swiftplus.core.network.model.XtreamUserInfoDTO
import com.maher.swiftplus.core.network.MediaAccountRemoteDataSource
import com.maher.swiftplus.domain.model.DomainError
import com.maher.swiftplus.domain.model.DomainResult
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.mockito.kotlin.any
import org.mockito.kotlin.doReturn
import org.mockito.kotlin.mock
import org.mockito.kotlin.whenever

class MediaAccountRepositoryImplTest {

    private fun createRepository(mockResponse: XtreamAuthResponse): MediaAccountRepositoryImpl {
        val remoteDataSource = mock<MediaAccountRemoteDataSource> {
            onBlocking { authenticate(any(), any(), any()) } doReturn mockResponse
        }
        return MediaAccountRepositoryImpl(remoteDataSource)
    }

    private fun mockResponse(auth: Int, status: String?) = XtreamAuthResponse(
        userInfo = XtreamUserInfoDTO(
            auth = auth,
            status = status,
            expDate = "123",
            activeCons = "0",
            maxConnections = "1"
        )
    )

    @Test
    fun `when auth is 0, returns InvalidCredentials`() = runBlocking {
        val repository = createRepository(mockResponse(0, "Active"))
        val result = repository.authenticate("url", "user", "pass")
        assertTrue(result is DomainResult.Error)
        assertEquals(DomainError.InvalidCredentials, (result as DomainResult.Error).error)
    }

    @Test
    fun `when auth is 1 and status is exact active, returns Success`() = runBlocking {
        val repository = createRepository(mockResponse(1, "Active"))
        val result = repository.authenticate("url", "user", "pass")
        assertTrue(result is DomainResult.Success)
    }

    @Test
    fun `when auth is 1 and status is lowercase active, returns Success`() = runBlocking {
        val repository = createRepository(mockResponse(1, "active"))
        val result = repository.authenticate("url", "user", "pass")
        assertTrue(result is DomainResult.Success)
    }

    @Test
    fun `when auth is 1 and status is ACTIVE uppercase, returns Success`() = runBlocking {
        val repository = createRepository(mockResponse(1, "ACTIVE"))
        val result = repository.authenticate("url", "user", "pass")
        assertTrue(result is DomainResult.Success)
    }

    @Test
    fun `when auth is 1 and status contains active with whitespace, returns Success`() = runBlocking {
        val repository = createRepository(mockResponse(1, "  active  "))
        val result = repository.authenticate("url", "user", "pass")
        assertTrue(result is DomainResult.Success)
    }

    @Test
    fun `when auth is 1 and status is inactive, returns AccountDisabled`() = runBlocking {
        val repository = createRepository(mockResponse(1, "inactive"))
        val result = repository.authenticate("url", "user", "pass")
        assertTrue(result is DomainResult.Error)
        assertEquals(DomainError.AccountDisabled, (result as DomainResult.Error).error)
    }

    @Test
    fun `when auth is 1 and status is INACTIVE, returns AccountDisabled`() = runBlocking {
        val repository = createRepository(mockResponse(1, "INACTIVE"))
        val result = repository.authenticate("url", "user", "pass")
        assertTrue(result is DomainResult.Error)
        assertEquals(DomainError.AccountDisabled, (result as DomainResult.Error).error)
    }

    @Test
    fun `when auth is 1 and status is expired, returns AccountExpired`() = runBlocking {
        val repository = createRepository(mockResponse(1, "Expired"))
        val result = repository.authenticate("url", "user", "pass")
        assertTrue(result is DomainResult.Error)
        assertEquals(DomainError.AccountExpired, (result as DomainResult.Error).error)
    }

    @Test
    fun `when auth is 1 and status is banned, returns AccountDisabled`() = runBlocking {
        val repository = createRepository(mockResponse(1, "Banned"))
        val result = repository.authenticate("url", "user", "pass")
        assertTrue(result is DomainResult.Error)
        assertEquals(DomainError.AccountDisabled, (result as DomainResult.Error).error)
    }

    @Test
    fun `when auth is 1 and status is disabled, returns AccountDisabled`() = runBlocking {
        val repository = createRepository(mockResponse(1, "Disabled"))
        val result = repository.authenticate("url", "user", "pass")
        assertTrue(result is DomainResult.Error)
        assertEquals(DomainError.AccountDisabled, (result as DomainResult.Error).error)
    }

    @Test
    fun `when network throws exception, returns NetworkError`() = runBlocking {
        val remoteDataSource = mock<MediaAccountRemoteDataSource> {
            onBlocking { authenticate(any(), any(), any()) }.thenThrow(RuntimeException("Network failure"))
        }
        val repository = MediaAccountRepositoryImpl(remoteDataSource)
        val result = repository.authenticate("url", "user", "pass")
        assertTrue(result is DomainResult.Error)
        assertEquals(DomainError.NetworkError, (result as DomainResult.Error).error)
    }
}
