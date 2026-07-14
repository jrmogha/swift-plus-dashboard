package com.maher.swiftplus

import com.maher.swiftplus.core.model.ServiceHost
import com.maher.swiftplus.core.model.MediaCredentials
import org.junit.Assert.assertEquals
import org.junit.Test

class AppModelTest {
    @Test
    fun `ServiceHost redacts its url in toString`() {
        val host = ServiceHost("https://secret.backend.com")
        assertEquals("ServiceHost(url=REDACTED)", host.toString())
    }

    @Test
    fun `MediaCredentials redacts username and password`() {
        val creds = MediaCredentials("my_user", "my_pass")
        assertEquals("MediaCredentials(user=***, pass=***)", creds.toString())
    }
}
