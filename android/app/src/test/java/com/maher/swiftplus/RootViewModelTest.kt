package com.maher.swiftplus

import com.maher.swiftplus.core.model.AppState
import com.maher.swiftplus.core.model.DomainError
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.advanceUntilIdle
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class RootViewModelTest {
    private val testDispatcher = StandardTestDispatcher()

    @Before
    fun setup() {
        Dispatchers.setMain(testDispatcher)
    }

    @After
    fun tearDown() {
        Dispatchers.resetMain()
    }

    @Test
    fun `test initial state resolves to LanguageSelection when no language selected`() = runTest {
        val deps = object : AppStateDependencies {
            override suspend fun hasSelectedLanguage() = false
            override suspend fun hasStoreActivation() = false
            override suspend fun isStoreActive() = false
            override suspend fun getStoreError() = null
            override suspend fun isAuthenticated() = false
        }
        val viewModel = RootViewModel(deps)
        advanceUntilIdle()
        assertEquals(AppState.LanguageSelection, viewModel.appState.value)
    }

    @Test
    fun `test state resolves to StoreActivation when language selected but no store`() = runTest {
        val deps = object : AppStateDependencies {
            override suspend fun hasSelectedLanguage() = true
            override suspend fun hasStoreActivation() = false
            override suspend fun isStoreActive() = false
            override suspend fun getStoreError() = null
            override suspend fun isAuthenticated() = false
        }
        val viewModel = RootViewModel(deps)
        advanceUntilIdle()
        assertEquals(AppState.StoreActivation, viewModel.appState.value)
    }
}
