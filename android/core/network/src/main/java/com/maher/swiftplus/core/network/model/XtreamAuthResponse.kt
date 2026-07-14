package com.maher.swiftplus.core.network.model

import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

@Serializable
data class XtreamAuthResponse(
    @SerialName("user_info")
    val userInfo: XtreamUserInfoDTO
)

@Serializable
data class XtreamUserInfoDTO(
    @SerialName("auth")
    val auth: Int? = 0,
    
    @SerialName("status")
    val status: String? = null,
    
    @SerialName("exp_date")
    val expDate: String? = null,
    
    @SerialName("active_cons")
    val activeCons: String? = null,
    
    @SerialName("max_connections")
    val maxConnections: String? = null,
    
    @SerialName("allowed_output_formats")
    val allowedOutputFormats: List<String>? = null,
    
    @SerialName("timezone")
    val timezone: String? = null
)
