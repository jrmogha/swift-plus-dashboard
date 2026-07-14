package com.maher.swiftplus.core.network

import dagger.Binds
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent

@Module
@InstallIn(SingletonComponent::class)
abstract class NetworkModule {

    @Binds
    abstract fun bindStoreActivationNetworkDataSource(
        impl: KtorStoreActivationDataSource
    ): StoreActivationNetworkDataSource

    @Binds
    abstract fun bindMediaAccountRemoteDataSource(
        impl: MediaAccountRemoteDataSourceImpl
    ): MediaAccountRemoteDataSource

    companion object {
        @dagger.Provides
        @javax.inject.Singleton
        fun provideHttpClient(): io.ktor.client.HttpClient {
            return NetworkClient.client
        }
    }
}
