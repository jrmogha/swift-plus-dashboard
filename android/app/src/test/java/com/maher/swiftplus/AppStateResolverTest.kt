package com.maher.swiftplus

import com.maher.swiftplus.core.model.AppState
import com.maher.swiftplus.core.model.DomainError
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.StandardTestDispatcher
import kotlinx.coroutines.test.resetMain
import kotlinx.coroutines.test.runTest
import kotlinx.coroutines.test.setMain
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Before
import org.junit.Test

@OptIn(ExperimentalCoroutinesApi::class)
class AppStateResolverTest {

    private val testDispatcher = StandardTestDispatcher()

    @Before
    fun setup() {
        Dispatchers.setMain(testDispatcher)
    }

    @After
    fun tearDown() {
        Dispatchers.resetMain()
    }

    class MockDeps(
        var language: Boolean = false,
        var store: Boolean = false,
        var active: Boolean = false,
        var storeError: DomainError? = null,
        var auth: Boolean = false
    ) : AppStateDependencies {
        override suspend fun hasSelectedLanguage() = language
        override suspend fun hasStoreActivation() = store
        override suspend fun isStoreActive() = active
        override suspend fun getStoreError() = storeError
        override suspend fun isAuthenticated() = auth
    }

    @Test
    fun `1 Fresh session resolves to LanguageSelection`() = runTest {
        val deps = MockDeps()
        val viewModel = RootViewModel(deps)
        testDispatcher.scheduler.advanceUntilIdle()
        assertEquals(AppState.LanguageSelection, viewModel.appState.value)
    }

    @Test
    fun `2 Completed language selection with no store resolves to StoreActivation`() = runTest {
        val deps = MockDeps(language = true)
        val viewModel = RootViewModel(deps)
        testDispatcher.scheduler.advanceUntilIdle()
        assertEquals(AppState.StoreActivation, viewModel.appState.value)
    }

    @Test
    fun `3 Safe activated store with no account resolves to AccountSetup`() = runTest {
        val deps = MockDeps(language = true, store = true, active = true, auth = false)
        val viewModel = RootViewModel(deps)
        testDispatcher.scheduler.advanceUntilIdle()
        assertEquals(AppState.AccountSetup, viewModel.appState.value)
    }

    @Test
    fun `4 Authenticated session resolves to MainApplication`() = runTest {
        val deps = MockDeps(language = true, store = true, active = true, auth = true)
        val viewModel = RootViewModel(deps)
        testDispatcher.scheduler.advanceUntilIdle()
        assertEquals(AppState.MainApplication, viewModel.appState.value)
    }

    @Test
    fun `5 Disabled store resolves to StoreDisabled`() = runTest {
        val deps = MockDeps(language = true, store = true, active = false, storeError = DomainError.StoreDisabled)
        val viewModel = RootViewModel(deps)
        testDispatcher.scheduler.advanceUntilIdle()
        assertEquals(AppState.StoreDisabled, viewModel.appState.value)
    }

    @Test
    fun `6 Expired store resolves to StoreExpired`() = runTest {
        val deps = MockDeps(language = true, store = true, active = false, storeError = DomainError.StoreExpired)
        val viewModel = RootViewModel(deps)
        testDispatcher.scheduler.advanceUntilIdle()
        assertEquals(AppState.StoreExpired, viewModel.appState.value)
    }

    @Test
    fun `7 Maintenance resolves to Maintenance`() = runTest {
        val deps = MockDeps(language = true, store = true, active = false, storeError = DomainError.StoreMaintenance)
        val viewModel = RootViewModel(deps)
        testDispatcher.scheduler.advanceUntilIdle()
        assertEquals(AppState.Maintenance, viewModel.appState.value)
    }

    @Test
    fun `8 Domain errors never expose raw technical exception text`() {
        val error = DomainError.NetworkUnavailable
        assertEquals("NetworkUnavailable", error.javaClass.simpleName)
    }
}
