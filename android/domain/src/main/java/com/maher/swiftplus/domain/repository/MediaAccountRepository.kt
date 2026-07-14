package com.maher.swiftplus.domain.repository

import com.maher.swiftplus.domain.model.DomainResult

interface MediaAccountRepository {
    suspend fun authenticate(baseUrl: String, username: String, password: String): DomainResult<Unit>
}
