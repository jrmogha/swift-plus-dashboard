package com.maher.swiftplus.core.security

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import com.maher.swiftplus.core.model.MediaCredentials
import com.maher.swiftplus.domain.CredentialStore
import kotlinx.serialization.encodeToString
import kotlinx.serialization.json.Json
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class AndroidKeyStoreCredentialStore(
    // In real implementation, inject File storage wrapper for the ciphertext
    private val saveCiphertext: (ByteArray) -> Unit,
    private val readCiphertext: () -> ByteArray?
) : CredentialStore {

    private val alias = "swiftplus_credential_key"
    private val transformation = "AES/GCM/NoPadding"
    private val androidKeyStore = "AndroidKeyStore"

    private fun getSecretKey(): SecretKey {
        val keyStore = KeyStore.getInstance(androidKeyStore).apply { load(null) }
        return if (keyStore.containsAlias(alias)) {
            keyStore.getKey(alias, null) as SecretKey
        } else {
            val keyGenerator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, androidKeyStore)
            val spec = KeyGenParameterSpec.Builder(
                alias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            )
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setRandomizedEncryptionRequired(true)
                .build()
            keyGenerator.init(spec)
            keyGenerator.generateKey()
        }
    }

    override suspend fun save(credentials: MediaCredentials) {
        val cipher = Cipher.getInstance(transformation)
        cipher.init(Cipher.ENCRYPT_MODE, getSecretKey())
        val iv = cipher.iv
        val json = Json.encodeToString(credentials)
        val encryptedData = cipher.doFinal(json.toByteArray(Charsets.UTF_8))
        
        // Output format: [IV Length (1 byte)] + [IV] + [Ciphertext]
        val output = ByteArray(1 + iv.size + encryptedData.size)
        output[0] = iv.size.toByte()
        System.arraycopy(iv, 0, output, 1, iv.size)
        System.arraycopy(encryptedData, 0, output, 1 + iv.size, encryptedData.size)
        
        saveCiphertext(output)
    }

    override suspend fun read(): MediaCredentials? {
        val data = readCiphertext() ?: return null
        return try {
            val ivLength = data[0].toInt()
            val iv = ByteArray(ivLength)
            val encryptedData = ByteArray(data.size - 1 - ivLength)
            
            System.arraycopy(data, 1, iv, 0, ivLength)
            System.arraycopy(data, 1 + ivLength, encryptedData, 0, encryptedData.size)
            
            val cipher = Cipher.getInstance(transformation)
            val spec = GCMParameterSpec(128, iv)
            cipher.init(Cipher.DECRYPT_MODE, getSecretKey(), spec)
            
            val decryptedData = cipher.doFinal(encryptedData)
            val json = String(decryptedData, Charsets.UTF_8)
            Json.decodeFromString<MediaCredentials>(json)
        } catch (e: Exception) {
            // Log corruption
            null
        }
    }

    override suspend fun update(credentials: MediaCredentials) {
        save(credentials) // AES/GCM makes atomic updates with new IV
    }

    override suspend fun delete() {
        val keyStore = KeyStore.getInstance(androidKeyStore).apply { load(null) }
        keyStore.deleteEntry(alias)
        saveCiphertext(ByteArray(0))
    }

    override suspend fun exists(): Boolean {
        return readCiphertext()?.isNotEmpty() == true
    }
}
