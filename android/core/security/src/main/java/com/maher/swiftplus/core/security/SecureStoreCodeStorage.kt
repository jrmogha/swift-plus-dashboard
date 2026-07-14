package com.maher.swiftplus.core.security

import android.content.Context
import androidx.security.crypto.EncryptedSharedPreferences
import androidx.security.crypto.MasterKey

interface SecureStoreCodeStorage {
    fun saveStoreCode(storeCode: String)
    fun getStoreCode(): String?
    fun clear()
}

class SecureStoreCodeStorageImpl(context: Context) : SecureStoreCodeStorage {

    private val masterKey = MasterKey.Builder(context)
        .setKeyScheme(MasterKey.KeyScheme.AES256_GCM)
        .build()

    private val sharedPreferences = EncryptedSharedPreferences.create(
        context,
        "swiftplus_secure_store_code",
        masterKey,
        EncryptedSharedPreferences.PrefKeyEncryptionScheme.AES256_SIV,
        EncryptedSharedPreferences.PrefValueEncryptionScheme.AES256_GCM
    )

    private val KEY_STORE_CODE = "secure_store_code"

    override fun saveStoreCode(storeCode: String) {
        sharedPreferences.edit().putString(KEY_STORE_CODE, storeCode).apply()
    }

    override fun getStoreCode(): String? {
        return sharedPreferences.getString(KEY_STORE_CODE, null)
    }

    override fun clear() {
        sharedPreferences.edit().remove(KEY_STORE_CODE).apply()
    }
}
