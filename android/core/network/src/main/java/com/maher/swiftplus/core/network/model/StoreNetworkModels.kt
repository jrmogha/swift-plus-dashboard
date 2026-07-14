package com.maher.swiftplus.core.network.model

import kotlinx.serialization.Serializable
import kotlinx.serialization.SerialName

@Serializable
data class ValidateStoreCodeRequest(
    @SerialName("store_code") val storeCode: String
)

@Serializable
data class ValidateStoreCodeResponse(
    @SerialName("access") val access: String,
    @SerialName("activation_token") val activationToken: String? = null,
    @SerialName("reason") val reason: String? = null,
    @SerialName("store") val store: StoreDetailsResponse? = null,
    @SerialName("announcements") val announcements: List<AnnouncementResponse>? = null
)

@Serializable
data class StoreDetailsResponse(
    @SerialName("id") val id: String,
    @SerialName("name") val name: String,
    @SerialName("store_code") val storeCode: String? = null,
    @SerialName("status") val status: String? = null,
    @SerialName("starts_at") val startsAt: String? = null,
    @SerialName("expires_at") val expiresAt: String? = null,
    @SerialName("grace_period_enabled") val gracePeriodEnabled: Boolean? = null,
    @SerialName("grace_period_hours") val gracePeriodHours: Int? = null,
    @SerialName("primary_color_hex") val primaryColorHex: String? = null,
    @SerialName("secondary_color_hex") val secondaryColorHex: String? = null,
    @SerialName("background_color_hex") val backgroundColorHex: String? = null,
    @SerialName("logo_url") val logoUrl: String? = null,
    @SerialName("splash_url") val splashUrl: String? = null,
    @SerialName("hero_banner_url") val heroBannerUrl: String? = null,
    @SerialName("support_url") val supportUrl: String? = null,
    @SerialName("support_whatsapp") val supportWhatsapp: String? = null,
    @SerialName("support_message") val supportMessage: String? = null,
    @SerialName("features") val features: StoreFeaturesResponse? = null
)

@Serializable
data class StoreFeaturesResponse(
    @SerialName("live_enabled") val liveEnabled: Boolean = true,
    @SerialName("movies_enabled") val moviesEnabled: Boolean = true,
    @SerialName("series_enabled") val seriesEnabled: Boolean = true,
    @SerialName("favorites_enabled") val favoritesEnabled: Boolean = true,
    @SerialName("continue_watching_enabled") val continueWatchingEnabled: Boolean = true,
    @SerialName("parental_controls_enabled") val parentalControlsEnabled: Boolean = true,
    @SerialName("airplay_enabled") val airplayEnabled: Boolean = true,
    @SerialName("picture_in_picture_enabled") val pictureInPictureEnabled: Boolean = true
)

@Serializable
data class AnnouncementResponse(
    @SerialName("id") val id: String,
    @SerialName("type") val type: String,
    @SerialName("title") val title: String? = null,
    @SerialName("body") val body: String? = null,
    @SerialName("image_url") val imageUrl: String? = null,
    @SerialName("destination_url") val destinationUrl: String? = null,
    @SerialName("is_active") val isActive: Boolean = true,
    @SerialName("ticker_duration_seconds") val tickerDurationSeconds: Int? = null
)

@Serializable
data class GetRuntimeConfigRequest(
    @SerialName("activation_token") val activationToken: String
)

@Serializable
data class GetRuntimeConfigResponse(
    @SerialName("xtream_base_url") val xtreamBaseUrl: String? = null,
    @SerialName("error") val error: String? = null,
    @SerialName("reason") val reason: String? = null
)
