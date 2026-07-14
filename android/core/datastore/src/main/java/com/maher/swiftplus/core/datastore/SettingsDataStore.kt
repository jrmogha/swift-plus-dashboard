package com.maher.swiftplus.core.datastore

import android.content.Context
import androidx.datastore.preferences.core.booleanPreferencesKey
import androidx.datastore.preferences.core.edit
import androidx.datastore.preferences.core.stringPreferencesKey
import androidx.datastore.preferences.preferencesDataStore
import dagger.hilt.android.qualifiers.ApplicationContext
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.map
import javax.inject.Inject
import javax.inject.Singleton

val Context.settingsDataStore by preferencesDataStore(name = "swiftplus_settings")

@Singleton
class SettingsDataStore @Inject constructor(
    @ApplicationContext private val context: Context
) {
    private val LANGUAGE_COMPLETED = booleanPreferencesKey("language_selection_completed")
    private val SELECTED_LANGUAGE = stringPreferencesKey("selected_language")

    private val STORE_ACTIVATED = booleanPreferencesKey("store_activated")
    private val STORE_ID = stringPreferencesKey("store_id")
    private val STORE_PRIMARY_COLOR = stringPreferencesKey("store_primary_color")
    private val STORE_BACKGROUND_COLOR = stringPreferencesKey("store_background_color")
    private val STORE_LOGO_URL = stringPreferencesKey("store_logo_url")

    val hasSelectedLanguage: Flow<Boolean> = context.settingsDataStore.data.map { prefs ->
        prefs[LANGUAGE_COMPLETED] ?: false
    }

    val selectedLanguage: Flow<String?> = context.settingsDataStore.data.map { prefs ->
        prefs[SELECTED_LANGUAGE]
    }

    suspend fun saveLanguageSelection(languageCode: String) {
        context.settingsDataStore.edit { prefs ->
            prefs[SELECTED_LANGUAGE] = languageCode
            prefs[LANGUAGE_COMPLETED] = true
        }
    }

    val isStoreActivated: Flow<Boolean> = context.settingsDataStore.data.map { prefs ->
        prefs[STORE_ACTIVATED] ?: false
    }

    val storeId: Flow<String?> = context.settingsDataStore.data.map { prefs ->
        prefs[STORE_ID]
    }

    suspend fun saveStoreActivation(
        storeId: String,
        primaryColor: String?,
        backgroundColor: String?,
        logoUrl: String?
    ) {
        context.settingsDataStore.edit { prefs ->
            prefs[STORE_ACTIVATED] = true
            prefs[STORE_ID] = storeId
            primaryColor?.let { prefs[STORE_PRIMARY_COLOR] = it }
            backgroundColor?.let { prefs[STORE_BACKGROUND_COLOR] = it }
            logoUrl?.let { prefs[STORE_LOGO_URL] = it }
        }
    }
}
