package com.maher.swiftplus.domain

import com.maher.swiftplus.core.model.MediaCredentials

interface CredentialStore {
    suspend fun save(credentials: MediaCredentials)
    suspend fun read(): MediaCredentials?
    suspend fun update(credentials: MediaCredentials)
    suspend fun delete()
    suspend fun exists(): Boolean
}
