package com.maher.swiftplus.core.model

import kotlinx.serialization.Serializable

@Serializable
data class MediaCredentials(val user: String, val pass: String) {
    override fun toString(): String {
        return "MediaCredentials(user=***, pass=***)"
    }
}
