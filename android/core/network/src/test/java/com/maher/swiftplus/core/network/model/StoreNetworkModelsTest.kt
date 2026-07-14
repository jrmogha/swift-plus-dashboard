package com.maher.swiftplus.core.network.model

import kotlinx.serialization.json.Json
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class StoreNetworkModelsTest {

    private val json = Json { ignoreUnknownKeys = true }

    @Test
    fun `deserialize allowed response with full flat store and announcements`() {
        val payload = """
            {
              "access": "allowed",
              "reason": null,
              "activation_token": "header.payload.signature",
              "store": {
                "id": "e5b871c8-2b8e-4a6c-9a4f-0d6118d09e0a",
                "name": "SwiftPlus Premium",
                "store_code": "VIP123",
                "status": "active",
                "starts_at": "2024-01-01T00:00:00Z",
                "expires_at": "2025-01-01T00:00:00Z",
                "grace_period_enabled": true,
                "grace_period_hours": 24,
                "primary_color_hex": "#FF0000",
                "secondary_color_hex": "#00FF00",
                "background_color_hex": "#0000FF",
                "logo_url": "https://example.com/logo.png",
                "splash_url": "https://example.com/splash.png",
                "hero_banner_url": "https://example.com/hero.png",
                "support_url": "https://support.example.com",
                "support_whatsapp": "+1234567890",
                "support_message": "Need help?",
                "features": {
                  "live_enabled": true,
                  "movies_enabled": false,
                  "series_enabled": true,
                  "favorites_enabled": false,
                  "continue_watching_enabled": true,
                  "parental_controls_enabled": false,
                  "airplay_enabled": true,
                  "picture_in_picture_enabled": false
                }
              },
              "announcements": [
                {
                  "id": "a1",
                  "type": "banner",
                  "title": "Welcome",
                  "body": "Enjoy our service",
                  "image_url": "https://example.com/banner.png",
                  "destination_url": "https://example.com/promo",
                  "is_active": true,
                  "ticker_duration_seconds": 10
                }
              ]
            }
        """.trimIndent()

        val response = json.decodeFromString<ValidateStoreCodeResponse>(payload)
        
        assertEquals("allowed", response.access)
        assertEquals("header.payload.signature", response.activationToken)
        assertNull(response.reason)
        
        assertNotNull(response.store)
        assertEquals("e5b871c8-2b8e-4a6c-9a4f-0d6118d09e0a", response.store?.id)
        assertEquals("SwiftPlus Premium", response.store?.name)
        assertEquals("VIP123", response.store?.storeCode)
        assertEquals("#FF0000", response.store?.primaryColorHex)
        assertEquals("https://example.com/logo.png", response.store?.logoUrl)
        
        val features = response.store?.features
        assertNotNull(features)
        assertEquals(true, features?.liveEnabled)
        assertEquals(false, features?.moviesEnabled)
        assertEquals(true, features?.seriesEnabled)
        
        val announcements = response.announcements
        assertNotNull(announcements)
        assertEquals(1, announcements?.size)
        assertEquals("a1", announcements?.get(0)?.id)
        assertEquals("Welcome", announcements?.get(0)?.title)
    }

    @Test
    fun `deserialize grace response`() {
        val payload = """
            {
              "access": "grace",
              "reason": null,
              "activation_token": "grace.token.sig",
              "store": {
                "id": "abc",
                "name": "Grace Store"
              },
              "announcements": []
            }
        """.trimIndent()

        val response = json.decodeFromString<ValidateStoreCodeResponse>(payload)
        assertEquals("grace", response.access)
        assertEquals("grace.token.sig", response.activationToken)
        assertEquals("abc", response.store?.id)
        assertTrue(response.announcements?.isEmpty() == true)
    }

    @Test
    fun `deserialize invalid_code blocked response`() {
        val payload = """
            {
              "access": "blocked",
              "reason": "invalid_code"
            }
        """.trimIndent()

        val response = json.decodeFromString<ValidateStoreCodeResponse>(payload)
        assertEquals("blocked", response.access)
        assertEquals("invalid_code", response.reason)
        assertNull(response.activationToken)
        assertNull(response.store)
        assertNull(response.announcements)
    }

    @Test
    fun `deserialize maintenance blocked response`() {
        val payload = """
            {
              "access": "blocked",
              "reason": "maintenance"
            }
        """.trimIndent()

        val response = json.decodeFromString<ValidateStoreCodeResponse>(payload)
        assertEquals("blocked", response.access)
        assertEquals("maintenance", response.reason)
        assertNull(response.activationToken)
    }

    @Test
    fun `deserialize service_not_configured blocked response`() {
        val payload = """
            {
              "access": "blocked",
              "reason": "service_not_configured"
            }
        """.trimIndent()

        val response = json.decodeFromString<ValidateStoreCodeResponse>(payload)
        assertEquals("blocked", response.access)
        assertEquals("service_not_configured", response.reason)
        assertNull(response.activationToken)
    }
}
