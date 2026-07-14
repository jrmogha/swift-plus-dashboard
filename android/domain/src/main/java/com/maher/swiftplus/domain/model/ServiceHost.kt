package com.maher.swiftplus.domain.model

data class ServiceHost(
    val url: String,
    val storeMetadata: StoreMetadata? = null
)
