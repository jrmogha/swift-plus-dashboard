package com.maher.swiftplus.core.model

// Safe redacted toString
data class ServiceHost(val url: String) {
    override fun toString(): String {
        return "ServiceHost(url=REDACTED)"
    }
}
