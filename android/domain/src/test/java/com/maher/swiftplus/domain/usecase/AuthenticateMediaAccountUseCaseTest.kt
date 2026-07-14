package com.maher.swiftplus.domain.usecase

import com.google.common.truth.Truth.assertThat
import com.maher.swiftplus.core.model.MediaCredentials
import com.maher.swiftplus.domain.CredentialStore
import com.maher.swiftplus.domain.model.DomainError
import com.maher.swiftplus.domain.model.DomainResult
import com.maher.swiftplus.domain.model.StoreActivationData
import com.maher.swiftplus.domain.model.ServiceHost
import com.maher.swiftplus.domain.repository.MediaAccountRepository
import com.maher.swiftplus.domain.repository.ServiceHostRepository
import com.maher.swiftplus.domain.repository.StoreActivationRepository
import kotlinx.coroutines.test.runTest
import org.junit.Before
import org.junit.Test
import kotlinx.coroutines.flow.MutableStateFlow
import org.mockito.kotlin.any
import org.mockito.kotlin.doReturn
import org.mockito.kotlin.mock
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever

class AuthenticateMediaAccountUseCaseTest {

    private lateinit var serviceHostRepository: ServiceHostRepository
    private lateinit var storeActivationRepository: StoreActivationRepository
    private lateinit var mediaAccountRepository: MediaAccountRepository
    private lateinit var credentialStore: CredentialStore
    private lateinit var useCase: AuthenticateMediaAccountUseCase

    @Before
    fun setup() {
        serviceHostRepository = mock()
        storeActivationRepository = mock()
        mediaAccountRepository = mock()
        credentialStore = mock()

        useCase = AuthenticateMediaAccountUseCase(
            serviceHostRepository,
            storeActivationRepository,
            mediaAccountRepository,
            credentialStore
        )
    }

    @Test
    fun invoke_emptyLabel_returnsInvalidAccountLabel() = runTest {
        val result = useCase("", "user", "pass")
        assertThat(result).isInstanceOf(DomainResult.Error::class.java)
        assertThat((result as DomainResult.Error).error).isEqualTo(DomainError.InvalidAccountLabel)
    }

    @Test
    fun invoke_emptyUser_returnsInvalidUsername() = runTest {
        val result = useCase("Label", "", "pass")
        assertThat(result).isInstanceOf(DomainResult.Error::class.java)
        assertThat((result as DomainResult.Error).error).isEqualTo(DomainError.InvalidUsername)
    }

    @Test
    fun invoke_emptyPass_returnsInvalidPassword() = runTest {
        val result = useCase("Label", "user", "")
        assertThat(result).isInstanceOf(DomainResult.Error::class.java)
        assertThat((result as DomainResult.Error).error).isEqualTo(DomainError.InvalidPassword)
    }

    @Test
    fun invoke_successWithExistingServiceHost_savesCredentials() = runTest {
        whenever(serviceHostRepository.currentHost).doReturn(MutableStateFlow(ServiceHost("https://example.com")))
        whenever(mediaAccountRepository.authenticate("https://example.com", "user", "pass")).doReturn(DomainResult.Success(Unit))

        val result = useCase("Label", "user", "pass")

        assertThat(result).isInstanceOf(DomainResult.Success::class.java)
        verify(credentialStore).save(any())
    }

    @Test
    fun invoke_missingServiceHost_revalidatesAndAuthenticates() = runTest {
        whenever(serviceHostRepository.currentHost).doReturn(MutableStateFlow(null))
        whenever(storeActivationRepository.getStoreCode()).doReturn("CODE123")
        whenever(storeActivationRepository.validateStoreCode("CODE123")).doReturn(DomainResult.Success(StoreActivationData("TOKEN", null)))
        whenever(storeActivationRepository.verifyRuntimeConfig("TOKEN")).doReturn(DomainResult.Success("https://new.example.com"))
        
        whenever(mediaAccountRepository.authenticate("https://new.example.com", "user", "pass")).doReturn(DomainResult.Success(Unit))

        val result = useCase("Label", "user", "pass")

        assertThat(result).isInstanceOf(DomainResult.Success::class.java)
        verify(serviceHostRepository).setServiceHost(ServiceHost("https://new.example.com"))
        verify(credentialStore).save(any())
    }
}
