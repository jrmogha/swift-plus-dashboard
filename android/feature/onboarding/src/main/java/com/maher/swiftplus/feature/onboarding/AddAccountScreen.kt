package com.maher.swiftplus.feature.onboarding

import android.content.res.Configuration
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Text
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusDirection
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.hilt.navigation.compose.hiltViewModel
import com.maher.swiftplus.core.designsystem.components.*
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextPrimary
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextSecondary
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTypography
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusThemeExt

@Composable
fun AddAccountScreen(
    onAccountAdded: () -> Unit,
    modifier: Modifier = Modifier,
    viewModel: AddAccountViewModel = hiltViewModel()
) {
    val uiState by viewModel.uiState.collectAsState()
    val configuration = LocalConfiguration.current
    val isTablet = configuration.screenWidthDp >= 600
    val isLandscape = configuration.orientation == Configuration.ORIENTATION_LANDSCAPE
    val isTv = configuration.uiMode and Configuration.UI_MODE_TYPE_MASK == Configuration.UI_MODE_TYPE_TELEVISION

    LaunchedEffect(uiState) {
        if (uiState is AddAccountUiState.Success) {
            onAccountAdded()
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
                isTv -> 720.dp
                isLandscape && isTablet -> 560.dp
                isTablet -> 480.dp
                else -> 480.dp
            }

            SwiftPlusGlassPanel(
                modifier = Modifier
                    .widthIn(max = panelWidth)
                    .fillMaxWidth()
            ) {
                AddAccountContent(
                    uiState = uiState,
                    onSubmit = viewModel::authenticate,
                    isTv = isTv
                )
            }
        }
        
        val isLoading = uiState is AddAccountUiState.Validating ||
                        uiState is AddAccountUiState.Authenticating ||
                        uiState is AddAccountUiState.SavingCredentials
                        
        SwiftPlusLoadingOverlay(isLoading = isLoading)
    }
}

@Composable
private fun AddAccountContent(
    uiState: AddAccountUiState,
    onSubmit: (String, String, String) -> Unit,
    isTv: Boolean
) {
    var label by remember { mutableStateOf("") }
    var username by remember { mutableStateOf("") }
    var password by remember { mutableStateOf("") }
    val focusManager = LocalFocusManager.current

    Column(
        modifier = Modifier.padding(
            horizontal = if (isTv) SwiftPlusThemeExt.spacing.extraLarge else SwiftPlusThemeExt.spacing.large,
            vertical = if (isTv) SwiftPlusThemeExt.spacing.extraLarge else SwiftPlusThemeExt.spacing.expanded
        ),
        horizontalAlignment = Alignment.CenterHorizontally
    ) {
        SwiftPlusBrandMark(size = if (isTv) 72.dp else 56.dp)
        Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.large))

        Text(
            text = "Add Account",
            style = if (isTv) SwiftPlusTypography.displaySmall else SwiftPlusTypography.headlineMedium,
            color = SwiftPlusTextPrimary,
            textAlign = TextAlign.Center
        )
        
        Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.small))

        Text(
            text = "Enter your IPTV subscription details below.",
            style = SwiftPlusTypography.bodyMedium,
            color = SwiftPlusTextSecondary,
            textAlign = TextAlign.Center
        )

        Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.expanded))

        SwiftPlusTextField(
            value = label,
            onValueChange = { label = it },
            label = "Account Name",
            placeholder = "e.g. My Subscription",
            modifier = Modifier.fillMaxWidth(),
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Next),
            keyboardActions = KeyboardActions(onNext = { focusManager.moveFocus(FocusDirection.Down) })
        )
        
        Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.medium))

        SwiftPlusTextField(
            value = username,
            onValueChange = { username = it },
            label = "Username",
            placeholder = "Enter your username",
            modifier = Modifier.fillMaxWidth(),
            keyboardOptions = KeyboardOptions(imeAction = ImeAction.Next),
            keyboardActions = KeyboardActions(onNext = { focusManager.moveFocus(FocusDirection.Down) })
        )
        
        Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.medium))

        SwiftPlusTextField(
            value = password,
            onValueChange = { password = it },
            label = "Password",
            placeholder = "Enter your password",
            visualTransformation = PasswordVisualTransformation(),
            modifier = Modifier.fillMaxWidth(),
            keyboardOptions = KeyboardOptions(keyboardType = KeyboardType.Password, imeAction = ImeAction.Done),
            keyboardActions = KeyboardActions(onDone = {
                focusManager.clearFocus()
                onSubmit(label, username, password)
            })
        )

        if (uiState is AddAccountUiState.Error) {
            Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.medium))
            SwiftPlusErrorBanner(message = "Authentication Failed. Please check your credentials.")
        }

        Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.expanded))

        SwiftPlusPrimaryButton(
            text = "Sign In",
            onClick = {
                focusManager.clearFocus()
                onSubmit(label, username, password)
            },
            enabled = label.isNotBlank() && username.isNotBlank() && password.isNotBlank(),
            modifier = Modifier.fillMaxWidth()
        )
    }
}
