package com.maher.swiftplus.domain.model

data class StoreMetadata(
    val id: String,
    val name: String,
    val storeCode: String? = null,
    val status: String? = null,
    val startsAt: String? = null,
    val expiresAt: String? = null,
    val gracePeriodEnabled: Boolean? = null,
    val gracePeriodHours: Int? = null,
    val primaryColorHex: String? = null,
    val secondaryColorHex: String? = null,
    val backgroundColorHex: String? = null,
    val logoUrl: String? = null,
    val splashUrl: String? = null,
    val heroBannerUrl: String? = null,
    val supportUrl: String? = null,
    val supportWhatsapp: String? = null,
    val supportMessage: String? = null,
    val features: StoreFeatures? = null
)

data class StoreFeatures(
    val liveEnabled: Boolean,
    val moviesEnabled: Boolean,
    val seriesEnabled: Boolean,
    val favoritesEnabled: Boolean,
    val continueWatchingEnabled: Boolean,
    val parentalControlsEnabled: Boolean,
    val airplayEnabled: Boolean,
    val pictureInPictureEnabled: Boolean
)

data class StoreActivationData(
    val activationToken: String,
    val store: StoreMetadata?
)
