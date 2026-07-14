package com.maher.swiftplus

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.maher.swiftplus.core.model.AppState
import com.maher.swiftplus.core.model.DomainError
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.launch

interface AppStateDependencies {
    suspend fun hasSelectedLanguage(): Boolean
    suspend fun hasStoreActivation(): Boolean
    suspend fun isStoreActive(): Boolean
    suspend fun getStoreError(): DomainError?
    suspend fun isAuthenticated(): Boolean
}

class RootViewModel(private val deps: AppStateDependencies) : ViewModel() {

    private val _appState = MutableStateFlow<AppState>(AppState.Loading)
    val appState: StateFlow<AppState> = _appState

    init {
        resolveState()
    }

    fun resolveState() {
        viewModelScope.launch {
            if (!deps.hasSelectedLanguage()) {
                _appState.value = AppState.LanguageSelection
                return@launch
            }

            if (!deps.hasStoreActivation()) {
                _appState.value = AppState.StoreActivation
                return@launch
            }

            if (!deps.isStoreActive()) {
                val error = deps.getStoreError()
                _appState.value = when (error) {
                    is DomainError.StoreDisabled -> AppState.StoreDisabled
                    is DomainError.StoreExpired -> AppState.StoreExpired
                    is DomainError.StoreMaintenance -> AppState.Maintenance
                    else -> AppState.StoreActivationError
                }
                return@launch
            }

            if (!deps.isAuthenticated()) {
                _appState.value = AppState.AccountSetup
                return@launch
            }

            _appState.value = AppState.MainApplication
        }
    }
}
