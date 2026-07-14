package com.maher.swiftplus.core.security

import android.content.Context
import dagger.Module
import dagger.Provides
import dagger.hilt.InstallIn
import dagger.hilt.android.qualifiers.ApplicationContext
import dagger.hilt.components.SingletonComponent
import java.io.File
import javax.inject.Singleton
import com.maher.swiftplus.domain.CredentialStore

@Module
@InstallIn(SingletonComponent::class)
object SecurityModule {

    @Provides
    @Singleton
    fun provideSecureStoreCodeStorage(
        @ApplicationContext context: Context
    ): SecureStoreCodeStorage {
        return SecureStoreCodeStorageImpl(context)
    }

    @Provides
    @Singleton
    fun provideCredentialStore(
        @ApplicationContext context: Context
    ): CredentialStore {
        val file = File(context.filesDir, "credentials.enc")
        val atomicFile = androidx.core.util.AtomicFile(file)
        return AndroidKeyStoreCredentialStore(
            saveCiphertext = { data ->
                var stream: java.io.FileOutputStream? = null
                try {
                    stream = atomicFile.startWrite()
                    stream.write(data)
                    atomicFile.finishWrite(stream)
                } catch (e: Exception) {
                    stream?.let { atomicFile.failWrite(it) }
                    throw e
                }
            },
            readCiphertext = { if (file.exists()) atomicFile.readFully() else null }
        )
    }
}
