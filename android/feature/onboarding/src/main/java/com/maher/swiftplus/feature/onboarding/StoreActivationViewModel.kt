package com.maher.swiftplus.feature.onboarding

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.maher.swiftplus.domain.model.DomainError
import com.maher.swiftplus.domain.model.DomainResult
import com.maher.swiftplus.domain.usecase.ActivateStoreUseCase
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import javax.inject.Inject

sealed interface StoreActivationUiState {
    object Idle : StoreActivationUiState
    object Loading : StoreActivationUiState
    data class Error(val errorReason: String) : StoreActivationUiState
    object Success : StoreActivationUiState
}

@HiltViewModel
class StoreActivationViewModel @Inject constructor(
    private val activateStoreUseCase: ActivateStoreUseCase
) : ViewModel() {

    private val _uiState = MutableStateFlow<StoreActivationUiState>(StoreActivationUiState.Idle)
    val uiState: StateFlow<StoreActivationUiState> = _uiState.asStateFlow()

    fun submitStoreCode(code: String) {
        if (code.isBlank()) return
        
        viewModelScope.launch {
            _uiState.value = StoreActivationUiState.Loading
            
            when (val result = activateStoreUseCase(code)) {
                is DomainResult.Success -> {
                    _uiState.value = StoreActivationUiState.Success
                }
                is DomainResult.Error -> {
                    val errorMessage = when (result.error) {
                        DomainError.InvalidCode -> "store_error_invalid"
                        DomainError.StoreDeactivated, DomainError.Disabled -> "store_error_deactivated"
                        DomainError.Maintenance -> "store_error_maintenance"
                        DomainError.InvalidActivationToken, DomainError.ExpiredActivationToken, DomainError.InvalidActivationTokenPurpose -> "store_error_invalid_token"
                        DomainError.StoreIdMismatch -> "store_error_id_mismatch"
                        DomainError.ServiceNotConfigured -> "store_error_not_configured"
                        DomainError.Expired -> "store_error_expired"
                        DomainError.NotFound -> "store_error_not_found"
                        DomainError.InternalSafeError -> "store_error_internal"
                        DomainError.NetworkError -> "store_error_network"
                        DomainError.Unauthorized -> "store_error_unauthorized"
                        else -> "store_error_unknown"
                    }
                    _uiState.value = StoreActivationUiState.Error(errorMessage)
                }
            }
        }
    }

    fun resetState() {
        _uiState.value = StoreActivationUiState.Idle
    }
}
