package com.maher.swiftplus.data

import com.maher.swiftplus.data.repository.MediaAccountRepositoryImpl
import com.maher.swiftplus.data.repository.ServiceHostRepositoryImpl
import com.maher.swiftplus.data.repository.StoreActivationRepositoryImpl
import com.maher.swiftplus.domain.repository.MediaAccountRepository
import com.maher.swiftplus.domain.repository.ServiceHostRepository
import com.maher.swiftplus.domain.repository.StoreActivationRepository
import dagger.Binds
import dagger.Module
import dagger.hilt.InstallIn
import dagger.hilt.components.SingletonComponent

@Module
@InstallIn(SingletonComponent::class)
abstract class DataModule {

    @Binds
    abstract fun bindStoreActivationRepository(
        impl: StoreActivationRepositoryImpl
    ): StoreActivationRepository

    @Binds
    abstract fun bindMediaAccountRepository(
        impl: MediaAccountRepositoryImpl
    ): MediaAccountRepository

    @Binds
    abstract fun bindServiceHostRepository(
        impl: ServiceHostRepositoryImpl
    ): ServiceHostRepository
}
