package com.maher.swiftplus.feature.onboarding

import android.content.res.Configuration
import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalConfiguration

@Composable
fun LanguageSelectionScreen(
    onLanguageConfirmed: (String) -> Unit
) {
    val configuration = LocalConfiguration.current
    val isTv = configuration.uiMode and Configuration.UI_MODE_TYPE_MASK == Configuration.UI_MODE_TYPE_TELEVISION

    if (isTv) {
        LanguageSelectionTv(onLanguageConfirmed = onLanguageConfirmed)
    } else {
        LanguageSelectionMobile(onLanguageConfirmed = onLanguageConfirmed)
    }
}
