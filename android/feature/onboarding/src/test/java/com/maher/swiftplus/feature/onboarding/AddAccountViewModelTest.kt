package com.maher.swiftplus.feature.onboarding

import com.maher.swiftplus.domain.model.DomainError
import com.maher.swiftplus.domain.model.DomainResult
import com.maher.swiftplus.domain.usecase.AuthenticateMediaAccountUseCase
import io.mockk.coEvery
import io.mockk.mockk
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class AddAccountViewModelTest {

    private val testDispatcher = StandardTestDispatcher()
    private lateinit var useCase: AuthenticateMediaAccountUseCase
    private lateinit var viewModel: AddAccountViewModel

    @Before
    fun setup() {
        Dispatchers.setMain(testDispatcher)
        useCase = mockk()
        viewModel = AddAccountViewModel(useCase)
    }

    @After
    fun tearDown() {
        Dispatchers.resetMain()
    }

    @Test
    fun authenticate_success_updatesUiStateToSuccess() = runTest {
        coEvery { useCase("Label", "User", "Pass") } returns DomainResult.Success(Unit)

        viewModel.authenticate("Label", "User", "Pass")
        advanceUntilIdle()

        val state = viewModel.uiState.first()
        assertTrue(state is AddAccountUiState.Success)
    }

    @Test
    fun authenticate_failure_updatesUiStateToError() = runTest {
        coEvery { useCase("Label", "User", "Pass") } returns DomainResult.Error(DomainError.InvalidCredentials)

        viewModel.authenticate("Label", "User", "Pass")
        advanceUntilIdle()

        val state = viewModel.uiState.first()
        assertTrue(state is AddAccountUiState.Error)
        assertEquals(DomainError.InvalidCredentials, (state as AddAccountUiState.Error).error)
    }
}
