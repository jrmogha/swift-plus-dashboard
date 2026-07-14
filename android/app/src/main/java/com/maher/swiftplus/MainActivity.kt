package com.maher.swiftplus

import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.hilt.navigation.compose.hiltViewModel
import androidx.lifecycle.ViewModel
import androidx.lifecycle.ViewModelProvider
import com.maher.swiftplus.core.datastore.SettingsDataStore
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTheme
import com.maher.swiftplus.core.model.AppState
import com.maher.swiftplus.core.model.DomainError
import com.maher.swiftplus.feature.onboarding.LanguageSelectionScreen
import com.maher.swiftplus.feature.onboarding.LanguageSelectionViewModel
import com.maher.swiftplus.feature.onboarding.StoreActivationScreen
import dagger.hilt.android.AndroidEntryPoint
import kotlinx.coroutines.flow.first
import javax.inject.Inject

@AndroidEntryPoint
class MainActivity : ComponentActivity() {

    @Inject
    lateinit var settingsDataStore: SettingsDataStore

    @Inject
    lateinit var credentialStore: com.maher.swiftplus.domain.CredentialStore

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        
        val deps = object : AppStateDependencies {
            override suspend fun hasSelectedLanguage(): Boolean = settingsDataStore.hasSelectedLanguage.first()
            override suspend fun hasStoreActivation(): Boolean = settingsDataStore.isStoreActivated.first()
            override suspend fun isStoreActive(): Boolean = true // Mocked for now until phase 5
            override suspend fun getStoreError(): DomainError? = null
            override suspend fun isAuthenticated(): Boolean = credentialStore.exists()
        }
        
        val rootViewModel = ViewModelProvider(this, object : ViewModelProvider.Factory {
            override fun <T : ViewModel> create(modelClass: Class<T>): T = RootViewModel(deps) as T
        })[RootViewModel::class.java]
        
        setContent {
            SwiftPlusTheme {
                val appState by rootViewModel.appState.collectAsState()

                when (appState) {
                    AppState.Loading -> {
                        // Display blank screen or splash while loading
                    }
                    AppState.LanguageSelection -> {
                        val viewModel: LanguageSelectionViewModel = hiltViewModel()
                        LanguageSelectionScreen(
                            onLanguageConfirmed = { langCode ->
                                viewModel.selectLanguage(langCode)
                                // Force root view model to re-resolve state now that language is selected
                                rootViewModel.resolveState()
                            }
                        )
                    }
                    AppState.StoreActivation -> {
                        StoreActivationScreen(
                            onActivationSuccess = {
                                rootViewModel.resolveState()
                            }
                        )
                    }
                    AppState.AccountSetup -> {
                        com.maher.swiftplus.feature.onboarding.AddAccountScreen(
                            onAccountAdded = {
                                rootViewModel.resolveState()
                            }
                        )
                    }
                    AppState.MainApplication -> {
                        // Main application placeholder
                    }
                    else -> {
                        // Other states handled in future phases
                    }
                }
            }
        }
    }
}
