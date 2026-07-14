package com.maher.swiftplus.data.repository

import com.maher.swiftplus.core.datastore.SettingsDataStore
import com.maher.swiftplus.core.network.StoreActivationNetworkDataSource
import com.maher.swiftplus.core.network.model.GetRuntimeConfigRequest
import com.maher.swiftplus.core.network.model.ValidateStoreCodeRequest
import com.maher.swiftplus.domain.model.*
import com.maher.swiftplus.domain.repository.StoreActivationRepository
import com.maher.swiftplus.core.security.SecureStoreCodeStorage
import javax.inject.Inject

class StoreActivationRepositoryImpl @Inject constructor(
    private val networkDataSource: StoreActivationNetworkDataSource,
    private val settingsDataStore: SettingsDataStore,
    private val secureStoreCodeStorage: SecureStoreCodeStorage
) : StoreActivationRepository {

    override suspend fun validateStoreCode(storeCode: String): DomainResult<StoreActivationData> {
        return try {
            val response = networkDataSource.validateStoreCode(ValidateStoreCodeRequest(storeCode))
            
            if (response.access == "granted" || response.access == "allowed" || response.access == "grace") {
                val token = response.activationToken
                if (token != null) {
                    val storeMetadata = response.store?.let {
                        StoreMetadata(
                            id = it.id,
                            name = it.name,
                            storeCode = it.storeCode,
                            status = it.status,
                            startsAt = it.startsAt,
                            expiresAt = it.expiresAt,
                            gracePeriodEnabled = it.gracePeriodEnabled,
                            gracePeriodHours = it.gracePeriodHours,
                            primaryColorHex = it.primaryColorHex,
                            secondaryColorHex = it.secondaryColorHex,
                            backgroundColorHex = it.backgroundColorHex,
                            logoUrl = it.logoUrl,
                            splashUrl = it.splashUrl,
                            heroBannerUrl = it.heroBannerUrl,
                            supportUrl = it.supportUrl,
                            supportWhatsapp = it.supportWhatsapp,
                            supportMessage = it.supportMessage,
                            features = it.features?.let { feats ->
                                StoreFeatures(
                                    liveEnabled = feats.liveEnabled,
                                    moviesEnabled = feats.moviesEnabled,
                                    seriesEnabled = feats.seriesEnabled,
                                    favoritesEnabled = feats.favoritesEnabled,
                                    continueWatchingEnabled = feats.continueWatchingEnabled,
                                    parentalControlsEnabled = feats.parentalControlsEnabled,
                                    airplayEnabled = feats.airplayEnabled,
                                    pictureInPictureEnabled = feats.pictureInPictureEnabled
                                )
                            }
                        )
                    }
                    secureStoreCodeStorage.saveStoreCode(storeCode)
                    DomainResult.Success(StoreActivationData(token, storeMetadata))
                } else {
                    DomainResult.Error(DomainError.InternalSafeError)
                }
            } else {
                when (response.reason) {
                    "invalid_code" -> DomainResult.Error(DomainError.InvalidCode)
                    "maintenance" -> DomainResult.Error(DomainError.Maintenance)
                    "service_not_configured" -> DomainResult.Error(DomainError.ServiceNotConfigured)
                    "expired" -> DomainResult.Error(DomainError.Expired)
                    "disabled" -> DomainResult.Error(DomainError.Disabled)
                    else -> DomainResult.Error(DomainError.Unknown(response.reason))
                }
            }
        } catch (e: Exception) {
            DomainResult.Error(DomainError.NetworkError)
        }
    }

    override suspend fun verifyRuntimeConfig(activationToken: String): DomainResult<String?> {
        return try {
            val response = networkDataSource.getStoreRuntimeConfig(GetRuntimeConfigRequest(activationToken))
            if (response.error == null) {
                DomainResult.Success(response.xtreamBaseUrl)
            } else {
                when (response.reason) {
                    "invalid_activation_token" -> DomainResult.Error(DomainError.InvalidActivationToken)
                    "expired_activation_token" -> DomainResult.Error(DomainError.ExpiredActivationToken)
                    "invalid_activation_token_purpose" -> DomainResult.Error(DomainError.InvalidActivationTokenPurpose)
                    "store_id_mismatch" -> DomainResult.Error(DomainError.StoreIdMismatch)
                    "maintenance" -> DomainResult.Error(DomainError.Maintenance)
                    "service_not_configured" -> DomainResult.Error(DomainError.ServiceNotConfigured)
                    "disabled" -> DomainResult.Error(DomainError.Disabled)
                    "expired" -> DomainResult.Error(DomainError.Expired)
                    "not_found" -> DomainResult.Error(DomainError.NotFound)
                    "internal_safe_error" -> DomainResult.Error(DomainError.InternalSafeError)
                    else -> DomainResult.Error(DomainError.Unknown(response.reason))
                }
            }
        } catch (e: Exception) {
            DomainResult.Error(DomainError.NetworkError)
        }
    }

    override suspend fun saveActivationState(
        storeId: String,
        primaryColor: String?,
        backgroundColor: String?,
        logoUrl: String?
    ) {
        settingsDataStore.saveStoreActivation(storeId, primaryColor, backgroundColor, logoUrl)
    }

    override suspend fun getStoreCode(): String? {
        return secureStoreCodeStorage.getStoreCode()
    }
}
