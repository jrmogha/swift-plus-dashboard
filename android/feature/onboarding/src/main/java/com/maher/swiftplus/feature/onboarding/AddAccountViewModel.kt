package com.maher.swiftplus.feature.onboarding

import androidx.lifecycle.ViewModel
import androidx.lifecycle.viewModelScope
import com.maher.swiftplus.domain.model.DomainError
import com.maher.swiftplus.domain.model.DomainResult
import com.maher.swiftplus.domain.usecase.AuthenticateMediaAccountUseCase
import dagger.hilt.android.lifecycle.HiltViewModel
import kotlinx.coroutines.flow.MutableStateFlow
import kotlinx.coroutines.flow.StateFlow
import kotlinx.coroutines.flow.asStateFlow
import kotlinx.coroutines.launch
import javax.inject.Inject

sealed class AddAccountUiState {
    object Idle : AddAccountUiState()
    object Validating : AddAccountUiState()
    object Authenticating : AddAccountUiState()
    object SavingCredentials : AddAccountUiState()
    object Success : AddAccountUiState()
    data class Error(val error: DomainError) : AddAccountUiState()
}

@HiltViewModel
class AddAccountViewModel @Inject constructor(
    private val authenticateMediaAccountUseCase: AuthenticateMediaAccountUseCase
) : ViewModel() {

    private val _uiState = MutableStateFlow<AddAccountUiState>(AddAccountUiState.Idle)
    val uiState: StateFlow<AddAccountUiState> = _uiState.asStateFlow()

    fun authenticate(label: String, user: String, pass: String) {
        viewModelScope.launch {
            _uiState.value = AddAccountUiState.Validating
            
            _uiState.value = AddAccountUiState.Authenticating
            val result = authenticateMediaAccountUseCase(label, user, pass)
            
            when (result) {
                is DomainResult.Success -> {
                    _uiState.value = AddAccountUiState.Success
                }
                is DomainResult.Error -> {
                    _uiState.value = AddAccountUiState.Error(result.error)
                }
            }
        }
    }

    fun resetState() {
        _uiState.value = AddAccountUiState.Idle
    }
}
