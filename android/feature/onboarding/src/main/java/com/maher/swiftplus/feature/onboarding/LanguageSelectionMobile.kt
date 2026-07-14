package com.maher.swiftplus.feature.onboarding

import androidx.compose.foundation.layout.*
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import com.maher.swiftplus.core.designsystem.components.SwiftPlusBrandMark
import com.maher.swiftplus.core.designsystem.components.SwiftPlusGlassPanel
import com.maher.swiftplus.core.designsystem.components.SwiftPlusLanguageOption
import com.maher.swiftplus.core.designsystem.components.SwiftPlusScreenBackground
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextPrimary
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTextSecondary
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusTypography
import com.maher.swiftplus.core.designsystem.theme.SwiftPlusThemeExt

@Composable
fun LanguageSelectionMobile(onLanguageConfirmed: (String) -> Unit) {
    SwiftPlusScreenBackground {
        Box(
            modifier = Modifier
                .fillMaxSize()
                .padding(SwiftPlusThemeExt.spacing.medium),
            contentAlignment = Alignment.Center
        ) {
            SwiftPlusGlassPanel(
                modifier = Modifier
                    .widthIn(max = 480.dp)
                    .fillMaxWidth()
            ) {
                Column(
                    modifier = Modifier.padding(
                        horizontal = SwiftPlusThemeExt.spacing.large,
                        vertical = SwiftPlusThemeExt.spacing.expanded
                    ),
                    horizontalAlignment = Alignment.CenterHorizontally
                ) {
                    SwiftPlusBrandMark(size = 56.dp)
                    Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.large))
                    
                    Text(
                        text = "Select Language\nاختر اللغة",
                        style = SwiftPlusTypography.headlineMedium,
                        color = SwiftPlusTextPrimary,
                        textAlign = TextAlign.Center
                    )
                    Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.small))
                    
                    Text(
                        text = "Please choose your preferred language to continue.",
                        style = SwiftPlusTypography.bodyMedium,
                        color = SwiftPlusTextSecondary,
                        textAlign = TextAlign.Center
                    )
                    Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.expanded))
                    
                    SwiftPlusLanguageOption(
                        title = "العربية",
                        subtitle = "Arabic",
                        onClick = { onLanguageConfirmed("ar") }
                    )
                    
                    Spacer(modifier = Modifier.height(SwiftPlusThemeExt.spacing.medium))
                    
                    SwiftPlusLanguageOption(
                        title = "English",
                        subtitle = "English",
                        onClick = { onLanguageConfirmed("en") }
                    )
                }
            }
        }
    }
}
