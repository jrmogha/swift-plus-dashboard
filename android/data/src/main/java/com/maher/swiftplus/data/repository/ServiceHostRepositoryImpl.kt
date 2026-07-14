package com.maher.swiftplus.data.repository

import com.maher.swiftplus.domain.model.ServiceHost
import com.maher.swiftplus.domain.repository.ServiceHostRepository
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import javax.inject.Inject
import javax.inject.Singleton

@Singleton
class ServiceHostRepositoryImpl @Inject constructor() : ServiceHostRepository {

    private val _currentHost = MutableStateFlow<ServiceHost?>(null)
    override val currentHost: StateFlow<ServiceHost?> = _currentHost.asStateFlow()

    override fun setServiceHost(host: ServiceHost) {
        _currentHost.value = host
    }

    override fun clearServiceHost() {
        _currentHost.value = null
    }
}
