package com.maher.swiftplus.data.repository

import com.maher.swiftplus.core.network.MediaAccountRemoteDataSource
import com.maher.swiftplus.domain.model.DomainError
import com.maher.swiftplus.domain.model.DomainResult
import com.maher.swiftplus.domain.repository.MediaAccountRepository
import javax.inject.Inject

class MediaAccountRepositoryImpl @Inject constructor(
    private val remoteDataSource: MediaAccountRemoteDataSource
) : MediaAccountRepository {

    override suspend fun authenticate(baseUrl: String, username: String, password: String): DomainResult<Unit> {
        return try {
            val response = remoteDataSource.authenticate(baseUrl, username, password)
            if (response.userInfo.auth == 1) {
                val lowercaseStatus = response.userInfo.status?.trim()?.lowercase() ?: ""
                
                if (lowercaseStatus.contains("inactive")) {
                    return DomainResult.Error(DomainError.AccountDisabled)
                }
                if (lowercaseStatus.contains("expired")) {
                    return DomainResult.Error(DomainError.AccountExpired)
                }
                if (lowercaseStatus.contains("disabled") || lowercaseStatus.contains("banned")) {
                    return DomainResult.Error(DomainError.AccountDisabled)
                }
                
                // Apple implementation accepts if it contains "active" case-insensitively.
                // We use word boundaries to avoid accidentally matching other words.
                if (lowercaseStatus.isEmpty() || "\\bactive\\b".toRegex().containsMatchIn(lowercaseStatus)) {
                    return DomainResult.Success(Unit)
                }
                
                return DomainResult.Error(DomainError.InvalidCredentials)
            } else {
                DomainResult.Error(DomainError.InvalidCredentials)
            }
        } catch (e: Exception) {
            DomainResult.Error(DomainError.NetworkError)
        }
    }
}
