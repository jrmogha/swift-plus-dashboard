package com.maher.swiftplus.feature.onboarding

import android.content.res.Configuration
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import com.maher.swiftplus.core.designsystem.components.*
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextPrimary
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextSecondary
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTypography
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusThemeExt

@Composable
fun StoreActivationScreen(
    viewModel: StoreActivationViewModel = hiltViewModel(),
    onActivationSuccess: () -> Unit = {}
) {
    val uiState by viewModel.uiState.collectAsState()
    val configuration = LocalConfiguration.current
    val isTablet = configuration.screenWidthDp >= 600
    val isLandscape = configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
    val isTv = configuration.uiMode and Configuration.UI_MODE_TYPE_MASK == Configuration.UI_MODE_TYPE_TELEVISION

    LaunchedEffect(uiState) {
        if (uiState is StoreActivationUiState.Success) {
            onActivationSuccess()
        }
    }

    SwiftPlusScreenBackground {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(if (isTv) SwiftPlusThemeExt.spacing.extraLarge else SwiftPlusThemeExt.spacing.medium),
            contentAlignment = Alignment.Center
        ) {
            val panelWidth = when {
                isTv -> 680.dp
                isLandscape && isTablet -> 500.dp
                isTablet -> 400.dp
                else -> 480.dp
            }

            SwiftPlusGlassPanel(
                modifier = Modifier
                    .widthIn(max = panelWidth)
                    .fillMaxWidth()
            ) {
                StoreActivationContent(
                    uiState = uiState,
                    onSubmit = viewModel::submitStoreCode,
                    onReset = viewModel::resetState,
                    isTv = isTv
                )
            }
        }
        
        SwiftPlusLoadingOverlay(isLoading = uiState is StoreActivationUiState.Loading)
    }
}

@Composable
private fun StoreActivationContent(
    uiState: StoreActivationUiState,
    onSubmit: (String) -> Unit,
    onReset: () -> Unit,
    isTv: Boolean
) {
    var storeCode by remember { mutableStateOf("") }
    val errorReason = (uiState as? StoreActivationUiState.Error)?.errorReason ?: ""

    Column(
        modifier = Modifier.padding(
            horizontal = if (isTv) SwiftPlusThemeExt.spacing.extraLarge else SwiftPlusThemeExt.spacing.large,
            vertical = if (isTv) SwiftPlusThemeExt.spacing.extraLarge else SwiftPlusThemeExt.spacing.expanded
        ),
        horizontalAlignment = Alignment.CenterHorizontally,
        verticalArrangement = Arrangement.Center
    ) {
        SwiftPlusBrandMark(size = if (isTv) 72.dp else 56.dp)
        Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.large))

        Text(
            text = "Store Code",
            style = if (isTv) SwiftPlusTypography.displaySmall else SwiftPlusTypography.headlineMedium,
            color = SwiftPlusTextPrimary,
            textAlign = TextAlign.Center
        )
        
        Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.small))

        Text(
            text = "Enter the activation code provided by your service provider.",
            style = SwiftPlusTypography.bodyMedium,
            color = SwiftPlusTextSecondary,
            textAlign = TextAlign.Center
        )

        Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.expanded))

        SwiftPlusTextField(
            value = storeCode,
            onValueChange = { storeCode = it; onReset() },
            label = "Activation Code",
            placeholder = "e.g. 123456",
            isError = errorReason.isNotEmpty(),
            modifier = Modifier.fillMaxWidth(),
            keyboardOptions = KeyboardOptions(
                keyboardType = KeyboardType.Ascii,
                imeAction = ImeAction.Done
            ),
            keyboardActions = KeyboardActions(
                onDone = { onSubmit(storeCode) }
            )
        )

        if (errorReason.isNotEmpty()) {
            Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.medium))
            SwiftPlusErrorBanner(message = errorReason)
        }

        Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.expanded))

        SwiftPlusPrimaryButton(
            text = "Activate",
            onClick = { onSubmit(storeCode) },
            enabled = uiState !is StoreActivationUiState.Loading && storeCode.isNotBlank(),
            modifier = Modifier.fillMaxWidth()
        )
    }
}
