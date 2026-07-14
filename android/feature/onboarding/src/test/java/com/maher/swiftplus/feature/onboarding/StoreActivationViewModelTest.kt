package com.maher.swiftplus.feature.onboarding

import com.maher.swiftplus.domain.model.DomainError
import com.maher.swiftplus.domain.model.DomainResult
import com.maher.swiftplus.domain.usecase.ActivateStoreUseCase
import io.mockk.coEvery
import io.mockk.mockk
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class StoreActivationViewModelTest {

    private val activateStoreUseCase = mockk<ActivateStoreUseCase>()
    private lateinit var classUnderTest: StoreActivationViewModel
    private val testDispatcher = StandardTestDispatcher()

    @Before
    fun setup() {
        Dispatchers.setMain(testDispatcher)
        classUnderTest = StoreActivationViewModel(activateStoreUseCase)
    }

    @After
    fun tearDown() {
        Dispatchers.resetMain()
    }

    @Test
    fun `submitStoreCode with blank code does nothing`() = runTest {
        classUnderTest.submitStoreCode("   ")
        assertEquals(StoreActivationUiState.Idle, classUnderTest.uiState.value)
    }

    @Test
    fun `submitStoreCode success updates state to Success`() = runTest {
        coEvery { activateStoreUseCase(any()) } returns DomainResult.Success(Unit)
        
        classUnderTest.submitStoreCode("VALID_CODE")
        testDispatcher.scheduler.advanceUntilIdle()
        
        assertEquals(StoreActivationUiState.Success, classUnderTest.uiState.value)
    }

    @Test
    fun `submitStoreCode failure updates state to Error`() = runTest {
        coEvery { activateStoreUseCase(any()) } returns DomainResult.Error(DomainError.InvalidCode)
        
        classUnderTest.submitStoreCode("INVALID")
        testDispatcher.scheduler.advanceUntilIdle()
        
        val state = classUnderTest.uiState.value
        assertTrue(state is StoreActivationUiState.Error)
        assertEquals("store_error_invalid", (state as StoreActivationUiState.Error).errorReason)
    }
}
