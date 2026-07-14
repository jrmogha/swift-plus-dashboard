package com.maher.swiftplus.domain.repository

import com.maher.swiftplus.domain.model.ServiceHost
import kotlinx.coroutines.flow.StateFlow

interface ServiceHostRepository {
    val currentHost: StateFlow<ServiceHost?>
    
    fun setServiceHost(host: ServiceHost)
    fun clearServiceHost()
}
